#!/bin/bash
#
# recon_pipe.sh - Subdomain discovery -> DNS fingerprinting -> live host filter -> screenshots
# Usage:
#   ./recon_pipe.sh <domain>                          (uses saved output dir)
#   ./recon_pipe.sh <domain> --output /path/to/output  (sets output dir, then scans)
#   ./recon_pipe.sh --output /path/to/output            (just sets output dir, no scan)

set -uo pipefail

if [ -z "${HOME:-}" ]; then
    echo "[-] \$HOME is not set, can't find the config file"
    exit 1
fi

CONFIG_FILE="$HOME/.recon_pipe.conf"

TARGET=""
OUT_BASE=""
OUTPUT_FLAG_PASSED=0

while [ $# -gt 0 ]; do
    case "$1" in
        --output|--out)
            if [ $# -lt 2 ]; then
                echo "[-] --output needs a path"
                exit 1
            fi
            OUT_BASE="$2"
            OUTPUT_FLAG_PASSED=1
            shift 2
            ;;
        -h|--help)
            cat << HELP
recon_pipe - Subdomain discovery -> DNS fingerprinting -> live host filter -> screenshots

Usage:
  recon_pipe <domain>
  recon_pipe <domain> --output /path/to/output
  recon_pipe --output /path/to/output

Arguments:
  <domain>              Target domain to run recon against, e.g. example.com

Flags:
  --output, --out PATH  Set the output directory and save it for future runs.
                         Can be combined with a domain to set + scan in one go,
                         or run on its own to just update the saved path.
  -h, --help            Show this message and exit

Output directory:
  The first time you run --output, the path gets written to ~/.recon_pipe.conf.
  Every run after that reuses it automatically, you don't need to pass --output
  again unless you want to point it somewhere else.

  Running recon_pipe with a domain and no saved output dir yet will refuse to
  run rather than pick a default - set one first with --output.

What it does:
  1. Passive subdomain discovery via theHarvester
  2. DNS fingerprinting (A records, ASN) via dnsx
  3. Filters to live hosts via httpx
  4. Screenshots live hosts via gowitness

  Results land in <output_dir>/<domain>/ as FoundSubs.txt, DnsInfo.txt,
  LiveHosts.txt, and a Screenshots/ folder.

Requires theHarvester, jq, dnsx, httpx, and gowitness on \$PATH.
HELP
            exit 0
            ;;
        -*)
            echo "[-] unknown option: $1"
            exit 1
            ;;
        *)
            TARGET="$1"
            shift
            ;;
    esac
done

if [ "$OUTPUT_FLAG_PASSED" -eq 1 ]; then
    if [ -z "$OUT_BASE" ]; then
        echo "[-] --output needs a path"
        exit 1
    fi
    echo "OUTPUT_DIR=\"$OUT_BASE\"" > "$CONFIG_FILE"
    echo "[+] output directory saved: $OUT_BASE"
    if [ -z "$TARGET" ]; then
        exit 0
    fi
else
    if [ -f "$CONFIG_FILE" ]; then
        # shellcheck disable=SC1090
        . "$CONFIG_FILE"
        OUT_BASE="${OUTPUT_DIR:-}"
    fi
fi

if [ -z "$TARGET" ]; then
    echo "usage: $(basename "$0") <domain> [--output /path/to/output]"
    exit 1
fi

if [ -z "$OUT_BASE" ]; then
    echo "[-] no output directory set, use --output /path/to/output once to set it"
    exit 1
fi

# Fail fast instead of halfway through with a cryptic "command not found"
for bin in theHarvester jq dnsx httpx gowitness; do
    command -v "$bin" >/dev/null 2>&1 || { echo "[-] missing dependency: $bin"; exit 1; }
done

TARGET_DIR="$OUT_BASE/$TARGET"
SUBS="$TARGET_DIR/FoundSubs.txt"
DNSINFO="$TARGET_DIR/DnsInfo.txt"
SCREENSHOTS="$TARGET_DIR/Screenshots"
TEMP_JSON="$TARGET_DIR/temp_results"   # theHarvester appends .json itself

mkdir -p "$SCREENSHOTS"

echo "[+] starting recon on $TARGET -> $TARGET_DIR"

# Passive discovery first, everything downstream depends on this
cd "$TARGET_DIR" && theHarvester -d "$TARGET" -b all -f "$(basename "$TEMP_JSON")" > /dev/null 2>&1
cd - > /dev/null

# Strip ports, drop wildcards, dedupe
jq -r '.hosts[]?' "$TEMP_JSON.json" 2>/dev/null | sed 's/:.*//' | grep -v '^\*' | sort -u > "$SUBS"

if [ ! -s "$SUBS" ]; then
    echo "[-] nothing came back from theHarvester, bailing"
    rm -f "$TEMP_JSON.json" "$TEMP_JSON.xml"
    exit 1
fi

echo "[+] $(wc -l < "$SUBS") subs found, fingerprinting with dnsx"
dnsx -l "$SUBS" -a -asn -resp -no-color -o "$DNSINFO"

LIVE="$TARGET_DIR/LiveHosts.txt"
echo "[+] checking which ones are actually alive"
httpx -l "$SUBS" -silent -o "$LIVE"

if [ ! -s "$LIVE" ]; then
    echo "[-] no live hosts, skipping screenshots"
    rm -f "$TEMP_JSON.json" "$TEMP_JSON.xml"
    exit 0
fi

echo "[+] $(wc -l < "$LIVE") live hosts"

echo "[+] screenshotting with gowitness"
gowitness scan file -f "$LIVE" --screenshot-path "$SCREENSHOTS" --no-http=false 2>/dev/null

rm -f "$TEMP_JSON.json" "$TEMP_JSON.xml"
echo "[+] done, results in $TARGET_DIR"

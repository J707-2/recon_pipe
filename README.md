# recon_pipe

A recon pipeline that chains subdomain discovery, DNS fingerprinting, live host filtering, and screenshots into one command.

## What It Does

1. `theHarvester` runs passive subdomain discovery.
2. `dnsx` resolves the results and grabs ASN info.
3. `httpx` filters the list down to live hosts only.
4. `gowitness` screenshots whatever's left.

Each step feeds the next. If a step comes back empty, the script stops instead of running the remaining steps for nothing.

## Requirements

See `requirements.txt`. In short: `theHarvester`, `jq`, `dnsx`, `httpx`, and `gowitness` need to be on your `$PATH`. Kali ships most of this already. The ProjectDiscovery tools (`dnsx`, `httpx`) need to be installed separately with `go install`.

## Install

```
git clone <this repo>
cd recon_pipe
chmod +x recon_pipe.sh
```

Optionally move it onto your `$PATH` (e.g. `/usr/local/bin`) to run it as `recon_pipe` instead of `./recon_pipe.sh`.

## Usage

```
recon_pipe --output /path/to/output      # set where results go (saved for later)
recon_pipe example.com                   # scan, using the saved output dir
recon_pipe example.com --output /path    # set the output dir and scan in one shot
```

The output directory only needs to be set once. It's saved to `~/.recon_pipe.conf` and reused on every run after that, until it's changed again with `--output`.

Run `recon_pipe --help` for the full list of flags.

## Output

Results are saved to `<output_dir>/<domain>/`:

- `FoundSubs.txt`, deduped subdomain list
- `DnsInfo.txt`, dnsx output with A records and ASN info
- `LiveHosts.txt`, hosts that responded to httpx
- `Screenshots/`, gowitness output for live hosts

## Legal

This is offensive security tooling. It is meant for authorized penetration tests, bug bounty programs in scope, and your own infrastructure. Nothing else.

Running this against a target without explicit written permission is illegal in most places (CFAA in the US, Computer Misuse Act in the UK, and equivalents elsewhere), regardless of whether the tooling itself is "just recon." Confirm scope and authorization before pointing this at anything. The author is not liable for misuse.

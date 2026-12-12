#!/usr/bin/env python3
"""Send a sample Wazuh Mimikatz alert to a Shuffle webhook to test the workflow end-to-end.

Usage:
    python3 send_test_alert.py <SHUFFLE_WEBHOOK_URL> [--dry-run]

Only the Python standard library is used.
"""
import argparse
import json
import sys
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

SAMPLE = Path(__file__).resolve().parent.parent / "samples" / "wazuh_mimikatz_alert.json"


def build_payload() -> dict:
    payload = json.loads(SAMPLE.read_text(encoding="utf-8"))
    now = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.000+0000")
    payload["timestamp"] = now
    payload["all_fields"]["timestamp"] = now
    return payload


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("webhook", nargs="?", help="Shuffle webhook URL")
    ap.add_argument("--dry-run", action="store_true", help="print the payload instead of sending it")
    args = ap.parse_args()

    payload = build_payload()
    if args.dry_run or not args.webhook:
        print(json.dumps(payload, indent=2))
        return 0
    if not args.webhook.startswith(("http://", "https://")):
        print("Webhook must be an http(s) URL", file=sys.stderr)
        return 2

    req = urllib.request.Request(
        args.webhook,
        data=json.dumps(payload).encode(),
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=15) as resp:
        print(resp.status, resp.read().decode(errors="replace")[:500])
    return 0


if __name__ == "__main__":
    sys.exit(main())

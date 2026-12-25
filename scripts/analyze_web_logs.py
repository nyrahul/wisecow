#!/usr/bin/env python3
"""Summarize 404 responses, requested paths, and client IPs in a combined web log."""

import argparse
import re
import sys
from collections import Counter
from pathlib import Path


LOG_PATTERN = re.compile(
    r'^(?P<ip>\S+)\s+\S+\s+\S+\s+\[[^\]]+\]\s+'
    r'"(?P<method>\S+)\s+(?P<target>\S+)(?:\s+HTTP/\d(?:\.\d)?)?"\s+'
    r'(?P<status>\d{3})(?:\s|$)'
)


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Summarize common patterns in an Apache/Nginx combined access log."
    )
    parser.add_argument("log_file", type=Path, help="Path to the access log")
    parser.add_argument(
        "--top",
        type=int,
        default=5,
        help="Number of paths and IP addresses to show (default: 5)",
    )
    args = parser.parse_args()
    if args.top < 1:
        parser.error("--top must be at least 1")
    return args


def main() -> int:
    args = parse_args()
    try:
        log_lines = args.log_file.open(encoding="utf-8", errors="replace")
    except OSError as error:
        print(f"Cannot open {args.log_file}: {error}", file=sys.stderr)
        return 2

    requests = 0
    not_found = 0
    paths: Counter[str] = Counter()
    addresses: Counter[str] = Counter()
    malformed = 0

    with log_lines:
        for line in log_lines:
            match = LOG_PATTERN.match(line)
            if not match:
                malformed += 1
                continue
            requests += 1
            addresses[match["ip"]] += 1
            paths[match["target"].split("?", 1)[0]] += 1
            if match["status"] == "404":
                not_found += 1

    print(f"Parsed requests: {requests}")
    print(f"404 responses: {not_found}")
    print(f"Unparsed lines: {malformed}")
    print(f"Top {args.top} requested paths:")
    for path, count in paths.most_common(args.top):
        print(f"  {count:>6}  {path}")
    print(f"Top {args.top} client IP addresses:")
    for address, count in addresses.most_common(args.top):
        print(f"  {count:>6}  {address}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

"""Summarize Apache or Nginx common and combined access logs."""
import argparse
from collections import Counter
import re

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("file", type=argparse.FileType("r", errors="replace"))
args = parser.parse_args()
pattern = re.compile(r'^(\S+) \S+ \S+ \[[^\]]+\] "\S+ (\S+) HTTP/[\d.]+" (\d{3}) ')
clients, pages = Counter(), Counter()
missing = skipped = 0
for line in args.file:
    match = pattern.match(line)
    if not match:
        skipped += 1
        continue
    client, target, status = match.groups()
    clients[client] += 1
    pages[target.split("?", 1)[0]] += 1
    missing += status == "404"

print("Requests", sum(clients.values()))
print("404 errors", missing)
print("Skipped lines", skipped)
for label, counts in [("Top paths", pages), ("Top clients", clients)]:
    print(label)
    for item, count in counts.most_common(10):
        print(f"{count:6}  {item}")

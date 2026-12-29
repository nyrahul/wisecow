import json
from collections import Counter

LOG_FILE = "access.log"

ip_addresses = []
requested_pages = []
error_404_count = 0

with open(LOG_FILE, "r") as file:
    for line in file:
        try:
            log = json.loads(line)

            ip = log["request"]["remote_ip"]
            page = log["request"]["uri"]
            status = log["status"]

            ip_addresses.append(ip)
            requested_pages.append(page)

            if status == 404:
                error_404_count += 1

        except (json.JSONDecodeError, KeyError):
            continue

print("==================================")
print("       WEB SERVER LOG REPORT")
print("==================================")

print("\nTotal 404 Errors:")
print(error_404_count)

print("\nTop 5 Requested Pages:")

for page, count in Counter(requested_pages).most_common(5):
    print(f"{page} : {count} requests")

print("\nTop 5 IP Addresses:")

for ip, count in Counter(ip_addresses).most_common(5):
    print(f"{ip} : {count} requests")

print("\n==================================")
print("       ANALYSIS COMPLETED")
print("==================================")
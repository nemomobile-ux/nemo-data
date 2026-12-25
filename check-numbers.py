#!/usr/bin/env python3
# Checks the demo phone numbers and addresses: every contact number is in a range reserved for films and examples, and every number
# in commhistory-demo.json belongs to exactly one contact. Usage: check-numbers.py (from any directory)
import json
import os
import re
import sys

# Ranges reserved for fiction: Ofcom (UK), NANP 555-0100..0199 (US, Canada), ACMA (Australia, single numbers),
# ComReg (Ireland), ARCEP (France), PTS (Sweden)
RANGES = [
    r"\+447700900\d{3}",
    r"\+1[2-9]\d{2}55501\d{2}",
    r"\+61491570(006|110|156|157|158|159|313|737)",
    r"\+353890110\d{3}",
    r"\+3363998\d{4}",
    r"\+46701740(6(0[5-9]|[1-9]\d))",
]

directory = os.path.dirname(os.path.abspath(__file__))
vcf = open(os.path.join(directory, "addressbook-demo.vcf"), encoding="utf-8").read()
errors = []
contacts = {}
for line in vcf.splitlines():
    if not line.startswith("TEL"):
        continue
    number = line.split(":")[-1].replace(" ", "")
    national = re.search(r'X-EVOLUTION-E164=(\d+),"(\+\d+)"', line)
    if not national or national.group(2) + national.group(1) != number:
        errors.append(f"X-EVOLUTION-E164 does not match the number: {line}")
    if not any(re.fullmatch(pattern, number) for pattern in RANGES):
        errors.append(f"not in a fictional range: {number}")
    contacts[number] = contacts.get(number, 0) + 1

for number, count in contacts.items():
    if count > 1:
        errors.append(f"{count} contacts have {number}")
# Contacts and call history match numbers by their last 7 digits
endings = [number[-7:] for number in contacts]
if len(endings) != len(set(endings)):
    errors.append("two contact numbers end with the same 7 digits")

# Mail and web addresses use the reserved .example domain (RFC 2606), never a real company
for line in vcf.splitlines():
    if line.startswith(("EMAIL", "URL")) and not re.search(r"\.example(/.*)?$", line):
        errors.append(f"not a .example address: {line}")

events = json.load(open(os.path.join(directory, "commhistory-demo.json"), encoding="utf-8"))
for event in events:
    if contacts.get(event["to"]) != 1:
        errors.append(f"commhistory-demo.json: {event['to']} is not the number of one contact")

for error in errors:
    print(error)
print(f"{len(contacts)} contact numbers, {len(events)} conversations and calls, {len(errors)} errors")
sys.exit(1 if errors else 0)

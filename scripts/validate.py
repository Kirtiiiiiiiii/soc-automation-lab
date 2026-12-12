#!/usr/bin/env python3
"""Validate repo configs: XML well-formed, JSON parses, Mimikatz rule and regex behave as expected."""
import json
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
errors = []

for p in ROOT.rglob("*.xml"):
    try:
        ET.parse(p)
    except ET.ParseError as e:
        errors.append(f"{p.relative_to(ROOT)}: {e}")

for p in ROOT.rglob("*.json"):
    try:
        json.loads(p.read_text(encoding="utf-8"))
    except json.JSONDecodeError as e:
        errors.append(f"{p.relative_to(ROOT)}: {e}")

# Rule 100002 checks
rule = ET.parse(ROOT / "configs/wazuh/local_rules.xml").find(".//rule[@id='100002']")
if rule is None:
    errors.append("rule 100002 missing")
else:
    field = rule.find("field")
    pattern = re.compile(field.text)
    if field.get("name") != "win.eventdata.originalFileName":
        errors.append("rule 100002 must match originalFileName")
    for name in ("mimikatz.exe", "MIMIKATZ.EXE"):
        if not pattern.search(name):
            errors.append(f"rule regex does not match {name}")
    if pattern.search("notepad.exe"):
        errors.append("rule regex matches notepad.exe")

# Shuffle SHA256 regex against the sample alert
sample = json.loads((ROOT / "samples/wazuh_mimikatz_alert.json").read_text())
m = re.search(r"SHA256=([0-9A-Fa-f]{64})", sample["text"]["win"]["eventdata"]["hashes"])
if not m:
    errors.append("SHA256 regex finds no hash in sample alert")

if errors:
    print("\n".join(errors))
    sys.exit(1)
print("All checks passed.")

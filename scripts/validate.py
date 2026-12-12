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

# TheHive alert body: required fields and types
body = json.loads((ROOT / "shuffle/thehive_alert_body.json").read_text())
for k in ("title", "description", "type", "source", "sourceRef"):
    if not body.get(k):
        errors.append(f"thehive_alert_body.json missing {k}")
if not isinstance(body.get("tags"), list):
    errors.append("thehive_alert_body.json: tags must be an array")

# Manager snippets: Mimikatz integration targets rule 100002; active response uses firewall-drop
mgr = ET.parse(ROOT / "configs/wazuh/ossec-manager-snippets.xml").getroot()
if "100002" not in [i.findtext("rule_id") for i in mgr.findall("integration")]:
    errors.append("no shuffle integration for rule 100002")
if mgr.findtext("active-response/command") != "firewall-drop":
    errors.append("active-response command should be firewall-drop")

# SSH sample must carry data.srcip (read by firewall-drop)
ssh = json.loads((ROOT / "samples/wazuh_ssh_bruteforce_alert.json").read_text())
if not re.fullmatch(r"\d{1,3}(\.\d{1,3}){3}", ssh["all_fields"]["data"].get("srcip", "")):
    errors.append("ssh sample missing valid data.srcip")

if errors:
    print("\n".join(errors))
    sys.exit(1)
print("All checks passed.")

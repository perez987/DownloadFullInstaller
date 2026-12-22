#!/usr/bin/env python3
"""Lists NSLocalizedString keys that are missing from any Languages/*.lproj/Localizable.strings.

Usage, from anywhere: python3 Xcode-project/Checks/check-strings.py
Only sees literal keys: keys passed as variables or built at run time are not checked.
"""
import json
import re
import subprocess
import sys
from pathlib import Path

source = Path(__file__).resolve().parent.parent / "DownloadFullInstaller"
literal = r'"((?:[^"\\]|\\.)*)"'
pattern = re.compile(rf'NSLocalizedString\(\s*{literal}|LocalizedText\(\s*{literal}|{literal}\.localized\(')

used = set()
for file in source.rglob("*.swift"):
    if "Backup" in file.parts:  # not compiled
        continue
    code = re.sub(r"^\s*//.*$", "", file.read_text(encoding="utf-8"), flags=re.M)
    for groups in pattern.findall(code):
        key = next((g for g in groups if g), "")
        if key:
            used.add(key.replace(r"\n", "\n").replace(r"\"", '"'))

tables = sorted(source.glob("Languages/*.lproj/Localizable.strings"))
if not used or not tables:
    sys.exit("No keys or no string tables found: check the paths in this script.")

missing = 0
for table in tables:
    output = subprocess.check_output(["plutil", "-convert", "json", "-o", "-", str(table)])
    for key in sorted(used - set(json.loads(output))):
        missing += 1
        print(f"{table.parent.name}: missing {key!r}")

print(f"{len(used)} keys, {len(tables)} languages, {missing} missing")
sys.exit(1 if missing else 0)

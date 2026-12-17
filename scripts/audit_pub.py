"""Query OSV for all locked hosted Dart packages (including test packages)."""
import json
import pathlib
import re
import urllib.request

lock = pathlib.Path("pubspec.lock").read_text()
blocks = re.split(r"(?m)^  ([a-zA-Z0-9_]+):\s*$", lock)
packages = []
for name, body in zip(blocks[1::2], blocks[2::2]):
    if not re.search(r"(?m)^    source: hosted$", body):
        continue
    match = re.search(r'(?m)^    version: "?([^"\n]+)"?$', body)
    if not match:
        raise SystemExit(f"Missing locked version: {name}")
    packages.append({"package": {"name": name, "ecosystem": "Pub"}, "version": match[1]})
if not packages:
    raise SystemExit("No hosted packages matched; cannot audit.")
request = urllib.request.Request(
    "https://api.osv.dev/v1/querybatch",
    data=json.dumps({"queries": packages}).encode(),
    headers={"Content-Type": "application/json"},
)
with urllib.request.urlopen(request, timeout=45) as response:
    results = json.load(response)["results"]
if len(results) != len(packages):
    raise SystemExit("Unexpected OSV response")
findings = 0
for package, result in zip(packages, results):
    for vulnerability in result.get("vulns", []):
        print(package["package"]["name"], package["version"], vulnerability["id"])
        findings += 1
print(f"OSV Pub: {len(packages)} locked hosted packages; {findings} advisory matches")
raise SystemExit(bool(findings))

import json
import re
import subprocess

data = json.loads(subprocess.check_output(["xcrun","simctl","list","devices","available","-j"], text=True))
candidates = []
for runtime, devices in data["devices"].items():
    if "iOS" not in runtime:
        continue
    version = tuple(int(n) for n in re.findall(r"\d+", runtime.split("iOS")[-1]))
    for device in devices:
        if device.get("isAvailable") and device["name"].startswith("iPhone"):
            candidates.append((version, "Pro" in device["name"], device["name"], device["udid"]))
if not candidates:
    raise SystemExit("No available iPhone simulator was found.")
print("SIMULATOR_UDID=" + max(candidates)[-1])

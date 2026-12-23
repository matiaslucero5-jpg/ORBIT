import os
from pathlib import Path
import re
import subprocess

candidates = []
for app in Path("/Applications").glob("Xcode*.app"):
    if "beta" in app.name.lower():
        continue
    developer = app / "Contents/Developer"
    try:
        output = subprocess.check_output(["xcodebuild", "-version"],
            env={**os.environ, "DEVELOPER_DIR":str(developer)}, text=True)
        match = re.search(r"Xcode (\d+)(?:\.(\d+))?(?:\.(\d+))?", output)
        if match:
            version = tuple(int(n or 0) for n in match.groups())
            if version >= (16,0,0):
                candidates.append((version, str(developer)))
    except (OSError, subprocess.CalledProcessError):
        continue
if not candidates:
    raise SystemExit("Xcode 16 or newer is required.")
print("DEVELOPER_DIR=" + max(candidates)[1])

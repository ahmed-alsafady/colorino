"""Print the UDID of an available simulator on the newest iOS runtime.

Usage: xcrun simctl list devices available -j | python3 pick-simulator.py iPhone|iPad
For iPad, the largest iPad Pro is preferred (App Store screenshot size),
then any iPad.
"""
import json
import sys

family = sys.argv[1]
data = json.load(sys.stdin)["devices"]
runtimes = sorted(
    (k for k in data if "iOS" in k),
    key=lambda k: [int(x) for x in k.rsplit("iOS-", 1)[1].split("-")],
)
for runtime in reversed(runtimes):
    devices = [d for d in data[runtime] if d["name"].startswith(family)]
    if family == "iPad":
        devices.sort(key=lambda d: (not d["name"].startswith("iPad Pro 13"), d["name"]))
    if devices:
        print(devices[0]["udid"], devices[0]["name"], sep="\t")
        break
else:
    sys.exit(f"No {family} simulator found")

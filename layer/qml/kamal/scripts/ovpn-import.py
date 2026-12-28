"""Import an .ovpn file as a persistent openvpn3 profile and print its name.

Usage: python3 -I ovpn-import.py /path/to/file.ovpn
On failure nothing stays imported; the reason goes to stderr.
"""
import json
import re
import subprocess
import sys
from pathlib import Path


def profile_name(stem, taken):
    # The name ends up in commands and an interface check, so keep it plain.
    base = re.sub(r"[^A-Za-z0-9._-]+", "-", stem).strip("-.")[:40] or "openvpn"
    name, n = base, 2
    while name in taken:  # openvpn3 allows duplicates, then refuses to start either
        name, n = f"{base}-{n}", n + 1
    return name


def openvpn3(*args):
    try:
        r = subprocess.run(["openvpn3", *args], capture_output=True, text=True,
                           stdin=subprocess.DEVNULL, timeout=20)
    except FileNotFoundError:
        sys.exit("openvpn3 is not installed")
    except subprocess.TimeoutExpired:
        sys.exit("openvpn3 did not answer")
    if r.returncode:
        lines = (r.stderr + r.stdout).strip().splitlines()
        sys.exit(lines[-1].split("** ERROR **")[-1].strip() if lines else "openvpn3 failed")
    return r.stdout


def profiles():
    return json.loads(openvpn3("configs-list", "--json") or "{}")


def main(path):
    before = profiles()
    name = profile_name(Path(path).stem, {p["name"] for p in before.values()})
    openvpn3("config-import", "--config", path, "--name", name, "--persistent")
    # openvpn3 accepts a file that is no VPN profile with only a warning.
    for obj, p in profiles().items():
        if obj not in before and p["name"] == name and not p["valid"]:
            openvpn3("config-remove", "--path", obj, "--force")
            sys.exit("This is not a complete OpenVPN profile." + p.get("invalid_reason", "").replace(
                " Configuration profile is missing required options:", " Missing:"))
    print(name)


if __name__ == "__main__":
    main(sys.argv[1])

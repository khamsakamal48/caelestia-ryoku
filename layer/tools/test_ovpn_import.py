"""Check ovpn-import.py against a fake openvpn3: python3 -I layer/tools/test_ovpn_import.py"""
import os
import subprocess
import sys
import tempfile
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "qml/kamal/scripts/ovpn-import.py"
FAKE = r'''#!/usr/bin/python3 -I
import json, os, sys
db = os.environ["FAKE_DB"]
d = json.load(open(db)) if os.path.exists(db) else {}
a = sys.argv[1:]
if a[0] == "configs-list":
    print(json.dumps(d))
elif a[0] == "config-import":
    assert a[1] == "--config" and a[3] == "--name" and a[5:] == ["--persistent"], a
    text = open(a[2]).read()
    if "missing.crt" in text:
        sys.exit("openvpn3/config-import: ** ERROR ** missing.crt : cannot open")
    d[f"/p/{len(d)}"] = {"name": a[4], "valid": "remote" in text, "invalid_reason": " Configuration profile is missing required options: --remote"}
elif a[0] == "config-remove":
    del d[a[2]]
json.dump(d, open(db, "w"))
'''

with tempfile.TemporaryDirectory() as t:
    t = Path(t)
    (t / "openvpn3").write_text(FAKE)
    (t / "openvpn3").chmod(0o755)
    env = dict(os.environ, PATH=f"{t}:{os.environ['PATH']}", FAKE_DB=str(t / "db"))

    def run(filename, text):
        (t / filename).write_text(text)
        r = subprocess.run([sys.executable, "-I", SCRIPT, t / filename], env=env, capture_output=True, text=True)
        return r.returncode, r.stdout.strip(), r.stderr.strip()

    assert run("My work; $(id).ovpn", "remote x") == (0, "My-work-id", "")
    assert run("My work; $(id).ovpn", "remote x") == (0, "My-work-id-2", "")
    assert run("--.ovpn", "remote x") == (0, "openvpn", "")
    saved = (t / "db").read_text()
    assert run("bad.ovpn", "junk") == (1, "", "This is not a complete OpenVPN profile. Missing: --remote")
    assert run("ca.ovpn", "remote x\nca missing.crt") == (1, "", "missing.crt : cannot open")
    assert (t / "db").read_text() == saved, "a failed import left a profile behind"
print("ok")

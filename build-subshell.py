#!/usr/bin/env python3
"""Build the kcaelestia subshell: Ryoku's official Caelestia port + this repo's layer.

  python3 -I build-subshell.py            build into ./store (a Ryostore source)
  python3 -I build-subshell.py --check    build in a temp dir only; fail if ./store is stale

Ryoku 2.0's store carries a plain-QML port of Caelestia (subshells/caelestia in
Ryoku-dev/ryostore). This script takes it at RYOSTORE_REV, renames it to
ITEM_ID so it can sit in a personal store, adds layer/qml (our own files, with
upstream-style `Caelestia.*` imports rewritten the way the official port does),
applies layer/patches.py (exact replacements that fail loudly when the official
file moves on), then runs Ryostore's own tools on the result: upstream.py derive
(scheme presets), build.py (validation, manifest.json, registry.json), the
item's tests, a QML compile check and layer/tools/check_layer.py.

To take a newer official Caelestia: bump RYOSTORE_REV, re-run, fix any patch
that no longer applies, then re-run ./install.sh.
"""
import argparse, hashlib, json, os, re, shutil, subprocess, sys, tempfile
from pathlib import Path

RYOSTORE_REPO = "https://github.com/Ryoku-dev/ryostore.git"
RYOSTORE_REV = "c02a0e9e460e2ee30d98bb5b856fc57521f86802"  # 2027-01-01, unstable-dev: caelestia 2.8.0, upstream d4880a2 (v2.7.0 + 7)
OFFICIAL_ID = "caelestia"
# At most 10 characters: Ryostore derives "<id>-<scheme>" contribution ids, capped at 31.
ITEM_ID = "kcaelestia"
ITEM_NAME = "Caelestia (Kamal)"
STORE_NAME = "Kamal"

HERE = Path(__file__).resolve().parent
LAYER = HERE / "layer"
STORE = HERE / "store"
CACHE = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "caelestia-ryoku"
RYOSTORE = CACHE / "ryostore"

# The official port's import rules (data/upstream/integration.json "transform"),
# applied to layer files so they can be written like upstream Caelestia.
IMPORT_RULES = {
    "Caelestia.Config": "config",
    "Caelestia.Components": "port/components",
    "Caelestia.I18n": "port/i18n",
    "Caelestia.Images": "port/images",
    "Caelestia.Models": "port/models",
    "Caelestia.Multimedia": "port/multimedia",
    "Caelestia.Scheme": "port/scheme",
    "Caelestia.Services": "port/services",
    "Caelestia.Shaders": "port/shaders",
    "Caelestia.State": "port/state",
    "Caelestia": "port/core",
    "M3Shapes": "port/shapes",
    "Quickshell.Hyprland": "port/hyprland",
}


def die(msg):
    sys.exit(f"build-subshell: {msg}")


def run(argv, **kw):
    return subprocess.run(argv, check=True, **kw)


def ryostore_checkout():
    if not (RYOSTORE / ".git").is_dir():
        shutil.rmtree(RYOSTORE, ignore_errors=True)
        RYOSTORE.parent.mkdir(parents=True, exist_ok=True)
        # Only the files used here: the whole store, with its history, is close to 1 GB.
        run(["git", "clone", "--quiet", "--filter=blob:none", "--no-checkout", RYOSTORE_REPO, str(RYOSTORE)])
        run(["git", "-C", str(RYOSTORE), "sparse-checkout", "set", "tools", f"subshells/{OFFICIAL_ID}"])
    have = subprocess.run(["git", "-C", str(RYOSTORE), "cat-file", "-e", RYOSTORE_REV + "^{commit}"],
                          capture_output=True).returncode == 0
    if not have:
        run(["git", "-C", str(RYOSTORE), "fetch", "--quiet", "origin"])
    run(["git", "-C", str(RYOSTORE), "checkout", "--quiet", "--force", RYOSTORE_REV])
    run(["git", "-C", str(RYOSTORE), "clean", "--quiet", "-fdx"])


def rewrite_imports(text, rel_to_qml):
    """`import Caelestia.Config` -> `import "<up>/config"`, as the official port does."""
    up = "/".join([".."] * rel_to_qml) if rel_to_qml else "."

    def sub(m):
        mod, alias = m.group(1), m.group(2) or ""
        target = IMPORT_RULES.get(mod)
        if target is None:
            return m.group(0)
        return f'import "{up}/{target}"{alias}'

    return re.sub(r'^import ((?:Caelestia(?:\.[A-Za-z0-9]+)?)|M3Shapes|Quickshell\.Hyprland)( as \w+)?[ \t]*$',
                  sub, text, flags=re.M)


def replace_once(path, old, new, label):
    text = path.read_text()
    n = text.count(old)
    if n != 1:
        die(f"{label}: expected the anchor exactly once in {path.name}, found {n}. "
            f"The official file changed; re-port this patch.\n--- anchor ---\n{old[:400]}")
    path.write_text(text.replace(old, new, 1))


def load_patches():
    ns = {}
    exec(compile((LAYER / "patches.py").read_text(), str(LAYER / "patches.py"), "exec"), ns)
    return ns["PATCHES"], ns.get("LAYER_VERSION", "1")


def layer_hash():
    h = hashlib.sha256()
    for p in sorted(LAYER.rglob("*")):
        if p.is_file() and "__pycache__" not in p.parts:
            h.update(p.relative_to(LAYER).as_posix().encode() + b"\0" + p.read_bytes())
    h.update(Path(__file__).read_bytes())
    return h.hexdigest()[:8]


def build(work: Path):
    src = RYOSTORE / "subshells" / OFFICIAL_ID
    item = work / "subshells" / ITEM_ID
    shutil.copytree(src, item, ignore=shutil.ignore_patterns("manifest.json"))

    toml = (item / "item.toml").read_text()
    official_version = re.search(r'^version = "([^"]+)"', toml, re.M).group(1)
    patches, layer_version = load_patches()
    version = f"{official_version}-kamal.{layer_version}+{layer_hash()}"

    # Identity: id, name, version, default preset.
    for old, new, label in [
        (f'id = "{OFFICIAL_ID}"\n', f'id = "{ITEM_ID}"\n', "item id"),
        ('name = "Caelestia"\n', f'name = "{ITEM_NAME}"\n', "item name"),
        (f'version = "{official_version}"\n', f'version = "{version}"\n', "item version"),
        ('id = "caelestia-default"', f'id = "{ITEM_ID}-default"', "preset id"),
        ('file = "data/presets/caelestia-default.json"', f'file = "data/presets/{ITEM_ID}-default.json"', "preset file"),
        ('official = false\n', 'official = false\n', "official flag"),
    ]:
        if old not in toml:
            die(f"item.toml: {label} anchor missing")
        toml = toml.replace(old, new, 1)
    toml = toml.replace('summary = "Framed Material 3 shell"',
                        'summary = "Framed Material 3 shell, with break reminders, AI usage and more"', 1)
    # Ryoku's control menu (Super+Escape) as a drawer in this frame; see
    # layer/qml/components/sidebar/kcaelestia-controls/Main.qml.
    toml = toml.replace("\n[[provides.preset]]\n", f"""
[[provides.sidebar]]
id = "{ITEM_ID}-controls"
name = "Caelestia Controls drawer"
description = "Ryoku's Controls, drawn as a drawer on the right border of Caelestia's frame."
entry = "qml/components/sidebar/{ITEM_ID}-controls/Main.qml"

[[provides.preset]]
""", 1)
    (item / "item.toml").write_text(toml)
    presets = item / "data" / "presets"
    default = json.loads((presets / "caelestia-default.json").read_text())
    default["components"]["sidebar"] = f"{ITEM_ID}-controls"
    (presets / f"{ITEM_ID}-default.json").write_text(json.dumps(default, indent=2) + "\n")
    (presets / "caelestia-default.json").unlink()
    # Scheme presets are re-derived under the new id by upstream.py below.
    for p in presets.glob("caelestia-*.json"):
        p.unlink()

    # Layer files: new files only, never silently replacing an official one.
    for p in sorted((LAYER / "qml").rglob("*")):
        if not p.is_file():
            continue
        rel = p.relative_to(LAYER / "qml")
        out = item / "qml" / rel
        if out.exists():
            die(f"layer/qml/{rel} would replace an official file; patch it in layer/patches.py instead")
        out.parent.mkdir(parents=True, exist_ok=True)
        if p.suffix in (".qml", ".js"):
            out.write_text(rewrite_imports(p.read_text(), len(rel.parts) - 1))
        else:
            shutil.copy2(p, out)  # binary assets (breaks/chime.wav)

    for i, patch in enumerate(patches):
        rel, old, new = patch
        replace_once(item / rel, old, new.replace("@ITEM_ID@", ITEM_ID), f"patch {i} ({rel})")

    (work / "ryostore.json").write_text(json.dumps({
        "schema": 1,
        "name": STORE_NAME,
        "description": "Caelestia on Ryoku with this machine's additions (caelestia-ryoku).",
        "categories": ["subshells"],
    }, indent=2) + "\n")

    # Behaviour allowlist: the official item's entries, re-keyed, plus our own.
    allow = json.loads((RYOSTORE / "tools" / "behaviour-allowlist.json").read_text())
    entries = [dict(e, item=f"subshells/{ITEM_ID}") for e in allow["entries"]
               if e.get("item") == f"subshells/{OFFICIAL_ID}"]
    own = LAYER / "behaviour-allowlist.json"
    if own.is_file():
        entries += [dict(e, item=f"subshells/{ITEM_ID}") for e in json.loads(own.read_text())]
    (work / "tools").mkdir()
    (work / "tools" / "behaviour-allowlist.json").write_text(
        json.dumps({"schema": allow["schema"], "entries": entries}, indent=2) + "\n")

    tools = RYOSTORE / "tools"
    env = dict(os.environ, PYTHONDONTWRITEBYTECODE="1")
    run([sys.executable, "-B", "upstream.py", "--root", str(work), "derive", ITEM_ID],
        cwd=tools, env=env, stdout=subprocess.DEVNULL)
    res = subprocess.run([sys.executable, "-B", "build.py", "--root", str(work)],
                         cwd=tools, env=env, capture_output=True, text=True)
    if res.returncode:
        die("Ryostore validation failed:\n" + res.stderr + res.stdout)
    for line in res.stderr.splitlines():
        print(f"  {line}", file=sys.stderr)

    # The item's own tests (as tools/test.py runs them) and a QML compile check
    # of every file we added or patched.
    tests = item / "tests"
    test_env = dict(env, PYTHONPATH=str(tools))
    if tests.is_dir():
        for t in sorted(tests.rglob("test_*.py")):
            r = subprocess.run([sys.executable, "-B", str(t)], cwd=item, env=test_env, capture_output=True, text=True)
            if r.returncode:
                die(f"item test {t.name} failed:\n{r.stdout[-3000:]}{r.stderr[-3000:]}")
        mjs = sorted(str(t) for t in tests.rglob("*.test.mjs"))
        if mjs and shutil.which("node"):
            r = subprocess.run(["node", "--test", *mjs], cwd=item, capture_output=True, text=True)
            if r.returncode:
                die(f"item node tests failed:\n{r.stdout[-3000:]}{r.stderr[-3000:]}")
    touched = {item / "qml" / p.relative_to(LAYER / "qml") for p in (LAYER / "qml").rglob("*.qml")}
    touched |= {item / rel for rel, _, _ in patches if rel.endswith(".qml")}
    paths = b"\0".join(str(p).encode() for p in sorted(touched))
    r = subprocess.run([sys.executable, "-B", "check_qml.py"], cwd=tools, input=paths, capture_output=True)
    if r.returncode:
        die("QML compile check failed:\n" + r.stderr.decode()[-4000:])
    r = subprocess.run([sys.executable, "-I", str(LAYER / "tools" / "check_layer.py"), str(item / "qml"), str(src / "qml"),
                        *map(str, sorted(touched))], capture_output=True, text=True)
    if r.returncode:
        die("the shell would refuse to load this:\n" + r.stderr)
    return version, official_version


def tree_digest(root: Path):
    h = hashlib.sha256()
    for p in sorted(root.rglob("*")):
        if p.is_file():
            h.update(p.relative_to(root).as_posix().encode() + b"\0" + p.read_bytes())
    return h.hexdigest()


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--check", action="store_true", help="fail when ./store is not what a build would write")
    args = ap.parse_args()

    ryostore_checkout()
    with tempfile.TemporaryDirectory(prefix="kcaelestia-build.") as tmp:
        work = Path(tmp)
        version, official = build(work)
        out = work / "out"
        out.mkdir()
        shutil.copy2(work / "ryostore.json", out / "ryostore.json")
        (out / "subshells").mkdir()
        shutil.copy2(work / "subshells" / "registry.json", out / "subshells" / "registry.json")
        shutil.copytree(work / "subshells" / ITEM_ID, out / "subshells" / ITEM_ID)
        if args.check:
            if not STORE.is_dir() or tree_digest(out) != tree_digest(STORE):
                die("./store is stale: run python3 -I build-subshell.py")
            print(f"store is current ({ITEM_ID} {version})")
            return
        tmp_store = STORE.with_name("store.tmp")
        shutil.rmtree(tmp_store, ignore_errors=True)
        shutil.copytree(out, tmp_store)
        shutil.rmtree(STORE, ignore_errors=True)
        tmp_store.rename(STORE)
    print(f"built {ITEM_ID} {version} (official {OFFICIAL_ID} {official}) into {STORE}")


if __name__ == "__main__":
    main()

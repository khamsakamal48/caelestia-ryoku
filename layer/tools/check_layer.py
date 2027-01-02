#!/usr/bin/env python3
"""Catch a property the layer sets on one of the item's own types that the type does not have.

  python3 -I check_layer.py ITEM_QML OFFICIAL_QML FILE...

The QML compile check passes these, and the shell then refuses to load the whole
frame. Each FILE is one the layer adds or patches. A name the type does not
declare still passes if the official port sets it anywhere, since it may belong to
a Qt or Quickshell base type that is not read here. build-subshell.py runs it on
every build, after Ryostore's own checks, which cover missing imports. It does not
replace looking at the desktop.
"""
import re, sys
from pathlib import Path

ASSIGN = re.compile(r"[ \t]*([a-z]\w*)[ \t]*:")
DECLARE = re.compile(r"\bproperty\s+(?:alias|[\w.]+(?:<[\w.]+>)?)\s+(\w+)")
SIGNAL = re.compile(r"\bsignal\s+(\w+)")
IMPORT = re.compile(r'^import "([^"]+)"(?: as (\w+))?[ \t]*$', re.M)


def blank(text):
    """Comments and strings replaced by spaces, so braces and names in them do not count."""
    return re.sub(r'//[^\n]*|/\*[\s\S]*?\*/|"(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\'|`(?:\\.|[^`\\])*`',
                  lambda m: re.sub(r"[^\n]", " ", m[0]), text)


def objects(code):
    """[type, {property: line}] for every `Type { ... }`, outermost first."""
    found, stack, line, start = [], [], 1, True
    i = 0
    while i < len(code):
        if start and stack and stack[-1]:
            m = ASSIGN.match(code, i)
            if m:
                stack[-1][1].setdefault(m[1], line)
        start = False
        c = code[i]
        if c in "{([":
            m = re.search(r"(?:^|[\s:])((?:[A-Z]\w*\.)?[A-Z]\w*)\s*$", code[max(0, i - 120):i]) if c == "{" else None
            stack.append([m[1], {}] if m else None)
            if m:
                found.append(stack[-1])
            start = c == "{"
        elif c in "})]":
            if stack:
                stack.pop()
        elif c == "\n":
            line += 1
            start = True
        elif c == ";":
            start = True
        i += 1
    return found


class Item:
    def __init__(self, root):
        self.root, self.exports, self.parsed = root, {}, {}
        for f in root.rglob("*.qml"):
            self.exports.setdefault(f.parent, {})[f.stem] = f
        for q in root.rglob("qmldir"):
            for m in re.finditer(r"^(?:singleton )?([A-Z]\w*) [\d.]+ (\S+)", q.read_text(), re.M):
                self.exports.setdefault(q.parent, {})[m[1]] = q.parent / m[2]

    def read(self, f):
        if f not in self.parsed:
            text = f.read_text()
            code = blank(text)
            self.parsed[f] = text, code, objects(code)
        return self.parsed[f]

    def resolve(self, f, name):
        """The item's file behind a type name used in f, or None."""
        alias, _, short = name.rpartition(".")
        for path, as_name in IMPORT.findall(self.read(f)[0]) + ([] if alias else [(".", "")]):
            hit = self.exports.get((f.parent / path).resolve(), {}).get(short)
            if hit and as_name == alias:
                return hit
        return None

    def declared(self, f, seen=()):
        """Properties and signal handlers a type declares, its base types in the item included."""
        _, code, objs = self.read(f)
        props = DECLARE.findall(code)
        names = {*props, *(f"on{n[0].upper()}{n[1:]}" for n in SIGNAL.findall(code) + [f"{p}Changed" for p in props])}
        base = self.resolve(f, objs[0][0]) if objs else None
        return names | self.declared(base, (*seen, f)) if base and base not in seen and base != f else names


def main():
    root, official = (Path(p).resolve() for p in sys.argv[1:3])
    item, problems = Item(root), []
    known = {n for f in official.rglob("*.qml") for _, props in objects(blank(f.read_text())) for n in props}
    for f in (Path(p).resolve() for p in sys.argv[3:]):
        _, code, objs = item.read(f)
        local = set(re.findall(r"\bcomponent ([A-Z]\w*)", code))
        for kind, props in objs:
            source = None if kind in local else item.resolve(f, kind)
            if source:
                for name in sorted(props.keys() - item.declared(source) - known - {"id"}):
                    problems.append(f"{f.relative_to(root)}:{props[name]}: {kind} has no property {name}")
    if problems:
        sys.exit("\n".join(problems))


if __name__ == "__main__":
    main()

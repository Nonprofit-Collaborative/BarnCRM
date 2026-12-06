#!/usr/bin/env python3
"""Warns about `@NamespaceAccessible` declarations that no other package can be using.

`@NamespaceAccessible` exists so another BarnCRM package can reach a `public` class or member, and every annotated signature becomes permanent API once a version is promoted (check-api-surface.py). An annotation nothing outside its own package uses only
widens that permanent surface. check-cross-package-visibility.py requires the annotation where
a module needs it; this is the reverse check.

A declaration counts as used, and is not reported, when:

- its name (class, inner type, field, method) appears as a word anywhere in another package's
  files (Apex, test classes included, LWC, metadata, JSON), comments and strings included;
- for a class outside Core, its name is also a string literal in its own package's Apex or a
  word in its own custom metadata or static resources (Core builds it by name), or it is the
  module's `<module key>PostInstall` class (ModuleSetups builds it by convention);
- it is a type named in the signature of another annotated declaration that is kept;
- it is a constructor of a used type, or a member of a used interface or enum.

So a report is a strong hint, never a false use: a name that appears elsewhere for another
reason keeps the annotation. `global` declarations are never reported.

Warn only: it prints the list and exits 0. Before the first promoted version, remove the
annotations it reports and run `check-api-surface.py --reset` (docs/contributor-guide/ci.md,
"Global and namespace-accessible API"); after it, a removal is a breaking change.

    python3 scripts/ci/check-unused-namespace-accessible.py
"""

import glob
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import apex_visibility as av  # noqa: E402
from apex_source import strip  # noqa: E402

ANNOTATION_LINE = re.compile(r"^\s*@NamespaceAccessible\s*$")
SETUP_SUFFIX = "postinstall"  # ModuleSetups.CLASS_SUFFIX: Core builds each module's setup class


def _words(text):
    return {w.lower() for w in re.findall(r"\w+", text)}


def _literals(raw):
    """Word tokens of string literals that are a bare name: 'GiftHandler', 'Outer.Inner'."""
    out = set()
    for value in re.findall(r"'((?:[^'\\]|\\.)*)'", raw):
        if re.fullmatch(r"\w+(?:\.\w+)?", value.strip()):
            out |= _words(value)
    return out


def package_tokens(root):
    """({package: words in its files}, {package: names it may build by name from itself})."""
    words, own = {}, {}
    for path in glob.glob(os.path.join(root, "packages/*/**/*"), recursive=True):
        if not os.path.isfile(path):
            continue
        rel = os.path.relpath(path, root).replace(os.sep, "/")
        pkg = rel.split("/")[1]
        try:
            with open(path, encoding="utf-8") as f:
                text = f.read()
        except (UnicodeDecodeError, OSError):
            continue
        words.setdefault(pkg, set()).update(_words(text))
        if rel.endswith(".cls"):
            own.setdefault(pkg, set()).update(_literals(text))
        elif "/customMetadata/" in rel or "/staticresources/" in rel:
            own.setdefault(pkg, set()).update(_words(text))
    return words, own


def annotation_line(raw_lines, decl_line):
    """The 1-based line of the `@NamespaceAccessible` above a declaration, or None."""
    i = decl_line - 2
    while i >= 0 and raw_lines[i].strip().startswith("@"):
        if ANNOTATION_LINE.match(raw_lines[i]):
            return i + 1
        i -= 1
    return None


def _header(text_lines, line):
    """The stripped declaration from its line up to its body, value or end."""
    rest = "\n".join(text_lines[line - 1 :])
    m = re.search(r"[{;=]", rest)
    return rest[: m.start()] if m else rest


def _decls(top):
    """Yield (owner, entry, qualified) for every type, member and constructor under a class."""
    yield None, top, top.qualified
    stack = [top]
    while stack:
        t = stack.pop()
        for c in t.ctors:
            yield t, c, f"{t.qualified}()"
        for entries in t.members.values():
            for e in entries:
                if isinstance(e, av.Type):
                    yield t, e, e.qualified
                    stack.append(e)
                else:
                    yield t, e, f"{t.qualified}.{e.name}"


def unused(root="."):
    """[(path, annotation line, qualified name)] for each annotation no other package uses."""
    index = av.load(root)
    words, own = package_tokens(root)
    # Classes another package builds by name through a channel no literal in the module shows:
    # kits, payment listeners and export finish handlers (apex_visibility.by_name_channels).
    channel = {
        name.lower().split(".")[0]: resolver for _, resolver, name in av.by_name_channels(index, root)
    }
    others = {}
    cands = []  # [class name, package, owner, entry, named elsewhere]
    for name, top in sorted(index.types.items()):
        if top.is_test:
            continue
        pkg = top.package
        if pkg not in others:
            others[pkg] = set().union(*(w for p, w in words.items() if p != pkg))
        by_name = own.get(pkg, set()) if pkg != "core" else set()
        for owner, entry, _ in _decls(top):
            if "namespaceaccessible" not in entry.annots or "global" in entry.mods:
                continue
            key = entry.name.lower()
            named = key in others[pkg] or (isinstance(entry, av.Type) and key in by_name)
            if entry is top and channel.get(key, pkg) != pkg:
                named = True  # built by name by another package
            if pkg != "core" and entry is top and key.endswith(SETUP_SUFFIX):
                named = True  # ModuleSetups builds '<module key>PostInstall' by name
            cands.append([name, pkg, owner, entry, named])

    used = set()  # id() of each kept entry

    def visible(t):
        return t is None or "global" in t.mods or id(t) in used

    changed = True
    while changed:
        changed = False
        for name, pkg, owner, entry, named in cands:
            if id(entry) in used or not visible(owner):
                continue
            if isinstance(entry, av.Type):
                ok = named
            elif entry.kind == "ctor":
                ok = True
            else:
                ok = named or owner.kind in ("interface", "enum")
            if ok:
                used.add(id(entry))
                changed = True
        # A type named in a kept declaration in its package stays, so that declaration compiles.
        kept = {}
        for name, pkg, owner, entry, named in cands:
            if id(entry) in used:
                kept.setdefault(pkg, set()).update(_words(_header(index.text[name].split("\n"), entry.line)))
        for c in cands:
            if isinstance(c[3], av.Type) and not c[4] and c[3].name.lower() in kept.get(c[1], ()):
                c[4] = True
                changed = True

    found = []
    for name, pkg, owner, entry, named in cands:
        if id(entry) in used:
            continue
        line = annotation_line(index.raw[name].split("\n"), entry.line)
        if line is not None:
            found.append((index.types[name].path, line, f"{owner.qualified}.{entry.name}" if owner else entry.qualified))
    return sorted(set(found))


def main():
    found = unused(".")
    for path, line, qualified in found:
        print(f"{path}:{line}: {qualified} is @NamespaceAccessible but no other package names it")
    if found:
        print(
            f"Warning: {len(found)} @NamespaceAccessible annotation(s) look unused. Each becomes "
            "permanent API once a version is promoted; drop it unless another package needs it."
        )
    else:
        print("Every @NamespaceAccessible declaration is named by another package.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

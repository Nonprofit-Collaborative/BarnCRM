#!/usr/bin/env python3
"""Fails when a module package names something another module package owns.

Every module depends on Core alone (sfdx-project.json), so a module may be installed without
any other, and a reference to a sibling module breaks its version build or its install in an
org that lacks that sibling. check-cross-package-visibility.py skips references into packages
that are not declared dependencies; this check is the one that catches them.

For each module it collects what the module owns: its top-level Apex classes, the custom
objects it creates, the fields it adds (to any object), its Lightning web components, Lightning
pages, tabs and quick actions. It then reads every packaged file of every other module and fails
on any of those names:

- Apex (tests included): a class, an object (`Gift__c`), a field written as `Object.Field__c`,
  or a field name no other package uses. Comments and string literals are left out, so a class
  built by name or an object read through describe (`Type.forName('X')`,
  `getGlobalDescribe().get('X__c')`), which is how Core's seams reach a module, stays allowed.
- LWC JavaScript and HTML: the same names, `c/component` imports, `<c-component>` tags and
  `@salesforce/apex` or `@salesforce/schema` imports. Comments and string literals other than
  import sources are left out.
- Metadata XML (pages, tabs, layouts, quick actions, permission sets and so on), with
  `description`, `inlineHelpText`, `label`, `masterLabel` and `helpText` text left out.

Jest tests (`__tests__`, never packaged), custom metadata records and static resources are data
read by name at run time, so they are not read.

    python3 scripts/ci/check-module-isolation.py
"""

import glob
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import apex_visibility as av  # noqa: E402
from apex_source import strip  # noqa: E402

CORE = "core"
SKIPPED_DIRS = ("__tests__", "customMetadata", "staticresources")
JS_COMMENT = re.compile(r"/\*.*?\*/|(?<![:\w])//[^\n]*", re.S)
JS_STRING = re.compile(r"'(?:\\.|[^'\\\n])*'|\"(?:\\.|[^\"\\\n])*\"|`(?:\\.|[^`\\])*`", re.S)
IMPORT_BEFORE = re.compile(r"(?:\bfrom|\bimport|\bimport\s*\()\s*$")
HTML_COMMENT = re.compile(r"<!--.*?-->", re.S)
XML_PROSE = re.compile(r"<(description|inlineHelpText|label|masterLabel|helpText)>.*?</\1>", re.S)
# An identifier, and the one after it when a dot follows (`Object.Field__c`).
IDENT = re.compile(r"(?<![\w-])([A-Za-z]\w*)(?=(?:\s*\.\s*([A-Za-z]\w*))?)")
COMPONENT = re.compile(r"c/\w+|c-[a-z0-9-]+|c:\w+")
BASE = os.path.join("main", "default")


def modules(root):
    with open(os.path.join(root, "sfdx-project.json"), encoding="utf-8") as f:
        project = json.load(f)
    return [os.path.basename(d["path"]) for d in project["packageDirectories"] if os.path.basename(d["path"]) != CORE]


def kebab(name):
    return re.sub(r"([A-Z])", lambda m: "-" + m.group(1).lower(), name)


def owned(root, pkg, classes):
    """{name: kind} for everything the package creates, and {field name: object}."""
    base = os.path.join(root, "packages", pkg, BASE)
    names = {c: "Apex class" for c in classes}
    for obj_meta in glob.glob(os.path.join(base, "objects", "*", "*.object-meta.xml")):
        names[os.path.basename(os.path.dirname(obj_meta))] = "object"
    fields = {}
    for field in glob.glob(os.path.join(base, "objects", "*", "fields", "*.field-meta.xml")):
        obj = os.path.basename(os.path.dirname(os.path.dirname(field)))
        fname = os.path.basename(field).split(".")[0]
        names[f"{obj}.{fname}"] = "field"
        fields[fname] = obj
    for bundle in glob.glob(os.path.join(base, "lwc", "*", "")):
        comp = os.path.basename(os.path.dirname(bundle))
        for ref in (f"c/{comp}", f"c-{kebab(comp)}", f"c:{comp}"):
            names[ref] = "component"
    for folder, suffix, kind in (
        ("flexipages", ".flexipage-meta.xml", "Lightning page"),
        ("tabs", ".tab-meta.xml", "tab"),
        ("quickActions", ".quickAction-meta.xml", "quick action"),
    ):
        for f in glob.glob(os.path.join(base, folder, "*" + suffix)):
            name = os.path.basename(f)[: -len(suffix)]
            names.setdefault(name, kind)  # an object's tab has the object's name
    return names, fields


def _keep_imports(text):
    def blank(m):
        return m.group(0) if IMPORT_BEFORE.search(text[max(0, m.start() - 12) : m.start()]) else '""'

    return JS_STRING.sub(blank, text)


def readable(path):
    """The text to search, with what is not a reference left out; None for other files."""
    with open(path, encoding="utf-8", errors="replace") as f:
        text = f.read()
    if path.endswith((".cls", ".trigger")):
        return strip(text)
    if path.endswith(".js"):
        return _keep_imports(JS_COMMENT.sub(lambda m: "\n" * m.group(0).count("\n"), text))
    if path.endswith(".html"):
        return HTML_COMMENT.sub(" ", text)
    if path.endswith(".xml"):
        return XML_PROSE.sub(" ", text)
    return None


def hits(text, names, bare_fields):
    """[(offset, name)] for each owned name in the text."""
    out = [(m.start(), m.group(0)) for m in COMPONENT.finditer(text) if m.group(0) in names]
    skip_to = -1
    for m in IDENT.finditer(text):
        if m.start() < skip_to:
            continue  # the field of an `Object.Field__c` already reported
        token = m.group(1)
        qualified = f"{token}.{m.group(2)}" if m.group(2) else None
        if token in names and names[token] not in ("component", "field"):
            out.append((m.start(), token))
        elif qualified in names:
            out.append((m.start(), qualified))
            skip_to = text.index(m.group(2), m.end()) + len(m.group(2))
        elif token in bare_fields:
            out.append((m.start(), token))
    return out


def packaged_files(root, pkg):
    for path in sorted(glob.glob(os.path.join(root, "packages", pkg, "**", "*"), recursive=True)):
        parts = path.replace("\\", "/").split("/")
        if os.path.isfile(path) and not any(d in parts for d in SKIPPED_DIRS):
            yield path


def main(root="."):
    index = av.load(root)
    mods = modules(root)
    field_count = {}
    for field in glob.glob(os.path.join(root, "packages", "*", BASE, "objects", "*", "fields", "*.field-meta.xml")):
        fname = os.path.basename(field).split(".")[0]
        field_count[fname] = field_count.get(fname, 0) + 1
    owner_of, kind_of, bare_owner = {}, {}, {}
    for pkg in mods:
        names, fields = owned(root, pkg, [n for n, t in index.types.items() if t.package == pkg])
        for name, kind in names.items():
            owner_of[name], kind_of[name] = pkg, kind
        for fname in fields:
            if field_count.get(fname) == 1:
                bare_owner[fname] = pkg
    failures = []
    for pkg in mods:
        theirs = {n: k for n, k in kind_of.items() if owner_of[n] != pkg}
        bare = {f for f, o in bare_owner.items() if o != pkg}
        for path in packaged_files(root, pkg):
            text = readable(path)
            if not text:
                continue
            seen = set()
            for offset, name in hits(text, theirs, bare):
                if name in seen:
                    continue
                seen.add(name)
                other = owner_of.get(name) or bare_owner[name]
                failures.append(
                    f"{os.path.relpath(path, root)}:{text.count(chr(10), 0, offset) + 1}: "
                    f"{pkg} names the {theirs.get(name, 'field')} {name} of {other}"
                )
    for f in failures:
        print(f)
    if failures:
        print(
            f"{len(failures)} reference(s) from one module to another. A module may depend on Core "
            "alone: move what both need into Core, or reach the other module through a Core seam "
            "found by name (docs/contributor-guide/dynamic-apex.md)."
        )
        return 1
    print(
        f"No module names another module's classes, objects, fields, components, pages, tabs or "
        f"quick actions ({len(mods)} modules)."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())

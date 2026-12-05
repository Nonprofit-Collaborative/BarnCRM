#!/usr/bin/env python3
"""Fails when an @AuraEnabled method takes a custom Apex type as a parameter.

In a namespaced org (the scratch org barn-ns, and every managed package install) the platform
does not fill a parameter whose type is an Apex class of the package, an inner class, or a
List, Set or Map holding one: the method receives an object with every field empty, or the call
fails with "An internal server error has occurred". A Jest mock and an unnamespaced org both
accept it, so only a namespaced org shows it (Gift Batch saveLines saved blank lines).

The fix is to take the value as JSON text: a `String <thing>Json` parameter read with
JSON.deserialize(json, Type) in a small private helper, with the component sending
JSON.stringify(...). Primitives, Id, Object, Map<String, Object>, List<String> and SObject
types are fine and are not flagged.

A method with a justified exception is listed in scripts/ci/aura-param-types-allowlist.txt as
`Class.method | reason` (the reason is mandatory). An entry fails once the method no longer
takes a custom type, so the list only shrinks.

    python3 scripts/ci/check-aura-param-types.py
"""

import glob
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from apex_source import is_test_class, strip  # noqa: E402

SOURCES = "packages/*/main/**/*.cls"
ALLOWLIST = os.path.join(HERE, "aura-param-types-allowlist.txt")
DECLARED = re.compile(r"\b(?:class|interface|enum)\s+(\w+)", re.I)
METHOD = re.compile(
    r"@AuraEnabled\b[^\n]*\n(?:\s*@\w+[^\n]*\n)*\s*(?:(?:public|global|static|override)\s+)+"
    r"[\w<>,\s.\[\]]+?\s+(\w+)\s*\(([^)]*)\)",
    re.I,
)


def split_top_level(text):
    """Splits on commas outside angle brackets, so Map<String, Object> stays one parameter."""
    parts, depth, current = [], 0, ""
    for char in text:
        if char == "<":
            depth += 1
        elif char == ">":
            depth -= 1
        if char == "," and depth == 0:
            parts.append(current)
            current = ""
        else:
            current += char
    parts.append(current)
    return parts


def sources():
    """(path, class name, stripped source) for every packaged Apex class, tests excluded."""
    found = []
    for path in sorted(glob.glob(SOURCES, recursive=True)):
        raw = open(path, encoding="utf-8").read()
        if is_test_class(raw):
            continue
        found.append((path, os.path.splitext(os.path.basename(path))[0], strip(raw)))
    return found


def custom_types(classes):
    """Lower-cased names of every Apex class, inner class, interface and enum in packages/."""
    names = set()
    for _, name, code in classes:
        names.add(name.lower())
        names.update(match.lower() for match in DECLARED.findall(code))
    return names


def findings(classes, names):
    """{Class.method: [(parameter, type)]} for each @AuraEnabled method with a custom type."""
    result = {}
    for path, class_name, code in classes:
        for match in METHOD.finditer(code):
            for parameter in split_top_level(match.group(2)):
                words = parameter.split()
                if len(words) < 2:
                    continue
                type_text = " ".join(words[:-1])
                tokens = [token.split(".")[-1].lower() for token in re.findall(r"[\w.]+", type_text)]
                if any(token in names for token in tokens):
                    key = f"{class_name}.{match.group(1)}"
                    result.setdefault(key, []).append((words[-1], type_text, path))
    return result


def allowlist():
    entries = {}
    if not os.path.exists(ALLOWLIST):
        return entries
    for number, line in enumerate(open(ALLOWLIST, encoding="utf-8"), 1):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        key, _, reason = line.partition("|")
        entries[key.strip()] = (reason.strip(), number)
    return entries


def main():
    classes = sources()
    found = findings(classes, custom_types(classes))
    allowed = allowlist()
    problems = []
    for key, (reason, number) in sorted(allowed.items()):
        if not reason:
            problems.append(f"{ALLOWLIST}:{number}: {key} has no reason after '|'")
        if key not in found:
            problems.append(
                f"{ALLOWLIST}:{number}: {key} no longer takes a custom Apex type; remove the entry"
            )
    for key, parameters in sorted(found.items()):
        if key in allowed:
            continue
        for name, type_text, path in parameters:
            problems.append(
                f"{path}: {key} takes '{type_text} {name}', a custom Apex type. In a namespaced "
                f"org it arrives empty; take 'String {name}Json' and JSON.deserialize it, and "
                "send JSON.stringify(...) from the component"
            )
    for problem in problems:
        print(problem)
    if problems:
        print(f"check-aura-param-types.py: FAILED, {len(problems)} problem(s) above")
        return 1
    print(f"check-aura-param-types.py: OK, no @AuraEnabled method takes a custom Apex type ({len(allowed)} allowed)")
    return 0


if __name__ == "__main__":
    sys.exit(main())

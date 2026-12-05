#!/usr/bin/env python3
"""Flags Lightning web components that hand the platform a custom API name written as a literal.

The packages ship as namespaced managed packages, and the source stays namespace-free
(check-namespace.sh). A name written as text, such as 'Ticket_Type__c', stays unprefixed in a
managed install, so Lightning Data Service, the UI API and the base components refuse it
("API Name Ticket_Type__c is invalid, did you mean barn__Ticket_Type__c?"). A schema import
(`import TICKET from '@salesforce/schema/Ticket_Type__c'`, then `TICKET.objectApiName`) carries
the prefix, so every name the platform reads must come from one.

Flagged, in each packages/*/main/default/lwc file (tests excluded, comments ignored):

- a quoted custom name (`X__c`, `X__r`, or a path holding one) on a line that names
  objectApiName(s), apiName, fieldApiName, fields, optionalFields, fieldName, getFieldValue,
  getFieldDisplayValue, getPicklistValues(ByRecordType), getObjectInfo(s), createRecord or
  updateRecord;
- a quoted custom name inside an array assigned to a constant whose name ends in FIELDS or
  OBJECTS (the lists handed to record forms and object info), or assigned to a constant whose
  name holds OBJECT;
- an unquoted custom key in a `defaults: { ... }` object (the hidden fields of a record form);
- `.fields.X__c`, a field read from object info or a record by a literal name;
- a bare custom name inside a gql`` query, outside its ${...} substitutions;
- in a template, object-api-name="X__c" or field-name="X__c" written as text.

Also flagged, in the same JavaScript files: any dynamic import with a `c/` specifier,
`import('c/x')` or `import("c/x")`. Packaging namespaces a static import but not a dynamic
one, so in a managed install the browser asks for `c:x` and the import fails. Import the
component statically; a module's screen is reached by navigation. This rule has no
allowlist.

Keys of plain objects an Apex controller builds (labels, DTO properties, settings keys that
Apex resolves) are not the platform's names and are not flagged. A justified exception is listed
in scripts/ci/lwc-namespace-allowlist.txt as `path: literal`, with the reason in a comment line
above it; a stale entry fails the check so the list only shrinks.

    python3 scripts/ci/check-lwc-namespace.py            the check
    python3 scripts/ci/check-lwc-namespace.py --list     every match, as allowlist lines
"""

import glob
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
ALLOWLIST = os.path.join(HERE, "lwc-namespace-allowlist.txt")

NAME = r"[A-Za-z][A-Za-z0-9_.]*__[cr](?:\.[A-Za-z0-9_.]+)?"
QUOTED = re.compile(r"(['\"`])(" + NAME + r")\1")
CONTEXT = re.compile(
    r"\b(?:objectApiNames?|apiName|fieldApiName|fields|optionalFields|fieldName|getFieldValue"
    r"|getFieldDisplayValue|getPicklistValues(?:ByRecordType)?|getObjectInfos?|createRecord"
    r"|updateRecord)\b"
)
LIST_CONST = re.compile(r"\bconst\s+[A-Z0-9_]*(?:FIELDS|OBJECTS)\s*=\s*\[([^\]]*)\]", re.S)
OBJECT_CONST = re.compile(r"\bconst\s+[A-Z0-9_]*OBJECT[A-Z0-9_]*\s*=\s*(['\"`])(" + NAME + r")\1")
DEFAULTS = re.compile(r"\bdefaults\s*:\s*\{([^}]*)\}", re.S)
UNQUOTED_KEY = re.compile(r"(?<![\w'\"`\[])([A-Za-z][A-Za-z0-9_]*__c)\s*:")
FIELD_READ = re.compile(r"\.fields\.([A-Za-z][A-Za-z0-9_]*__[cr])\b")
GQL = re.compile(r"gql`(.*?)`", re.S)
SUBSTITUTION = re.compile(r"\$\{[^}]*\}")
BARE = re.compile(r"\b([A-Za-z][A-Za-z0-9_]*__[cr])\b")
TEMPLATE_ATTR = re.compile(r"\b(?:object-api-name|field-name)\s*=\s*\"(" + NAME + r")\"")


def without_comments(text):
    """The source with comments blanked out, keeping every line break so line numbers hold."""

    def blank(match):
        return re.sub(r"[^\n]", " ", match.group(0))

    text = re.sub(r"/\*.*?\*/", blank, text, flags=re.S)
    return re.sub(r"(?<![:'\"\\])//[^\n]*", blank, text)


def line_of(text, index):
    return text.count("\n", 0, index) + 1


def js_matches(text):
    """(line, literal) for every flagged name in one JavaScript file."""
    code = without_comments(text)
    found = set()
    for number, line in enumerate(code.split("\n"), 1):
        if CONTEXT.search(line):
            for match in QUOTED.finditer(line):
                found.add((number, match.group(2)))
        for match in FIELD_READ.finditer(line):
            found.add((number, match.group(1)))
        for match in OBJECT_CONST.finditer(line):
            found.add((number, match.group(2)))
    for block in LIST_CONST.finditer(code):
        for match in QUOTED.finditer(block.group(1)):
            found.add((line_of(code, block.start(1) + match.start()), match.group(2)))
    for block in DEFAULTS.finditer(code):
        for match in UNQUOTED_KEY.finditer(block.group(1)):
            found.add((line_of(code, block.start(1) + match.start()), match.group(1)))
        for match in QUOTED.finditer(block.group(1)):
            found.add((line_of(code, block.start(1) + match.start()), match.group(2)))
    for block in GQL.finditer(code):
        body = SUBSTITUTION.sub(lambda m: re.sub(r"[^\n]", " ", m.group(0)), block.group(1))
        for match in BARE.finditer(body):
            found.add((line_of(code, block.start(1) + match.start()), match.group(1)))
    return found


def html_matches(text):
    code = re.sub(r"<!--.*?-->", lambda m: re.sub(r"[^\n]", " ", m.group(0)), text, flags=re.S)
    return {(line_of(code, m.start()), m.group(1)) for m in TEMPLATE_ATTR.finditer(code)}


def check_sources(sources):
    """Every (path, line, literal) flagged in {path: text}."""
    problems = []
    for path in sorted(sources):
        if "/__tests__/" in path:
            continue
        text = sources[path]
        matches = html_matches(text) if path.endswith(".html") else js_matches(text)
        problems.extend((path, line, literal) for line, literal in sorted(matches))
    return problems


def read_allowlist(path=ALLOWLIST):
    entries = set()
    if not os.path.exists(path):
        return entries
    with open(path, encoding="utf-8") as handle:
        for raw in handle:
            line = raw.strip()
            if line and not line.startswith("#"):
                file_part, _, literal = line.partition(":")
                entries.add((file_part.strip(), literal.strip()))
    return entries


def evaluate(problems, allowed):
    """(failures, stale) after the allowlist: unlisted matches, and entries nothing matched."""
    seen = {(path, literal) for path, _, literal in problems}
    failures = [p for p in problems if (p[0], p[2]) not in allowed]
    stale = sorted(allowed - seen)
    return failures, stale


def load_sources():
    sources = {}
    for pattern in ("packages/*/main/default/lwc/**/*.js", "packages/*/main/default/lwc/**/*.html"):
        for path in glob.glob(os.path.join(ROOT, pattern), recursive=True):
            relative = os.path.relpath(path, ROOT)
            with open(path, encoding="utf-8") as handle:
                sources[relative] = handle.read()
    return sources


DYNAMIC_IMPORT = re.compile(r"""import\(\s*['"]c/""")


def dynamic_c_imports(sources):
    """(path, line) for each dynamic import with a `c/` specifier, `import('c/x')`.

    Packaging namespaces a static `import X from 'c/x'`, but not the specifier of a dynamic
    import: in a managed install the browser asks for `markup://c:x`, finds no such component,
    and the import rejects. In the settings console that made every Core panel read as "not
    installed" (installed-package org, 2026-12-02). Import a Core component statically.
    """
    found = []
    for path in sorted(sources):
        if "/__tests__/" in path or not path.endswith(".js"):
            continue
        code = without_comments(sources[path])
        found.extend((path, line_of(code, m.start())) for m in DYNAMIC_IMPORT.finditer(code))
    return found


def main(argv):
    sources = load_sources()
    problems = check_sources(sources)
    dynamic = dynamic_c_imports(sources)
    for path, line in dynamic:
        print(
            f"{path}:{line}: a dynamic import('c/...') is not namespaced in a managed install, "
            "so it fails there; import the component statically."
        )
    if "--list" in argv:
        for path, _, literal in problems:
            print(f"{path}: {literal}")
        return 0
    failures, stale = evaluate(problems, read_allowlist())
    for path, line, literal in failures:
        print(
            f"{path}:{line}: '{literal}' is handed to the platform as text; use a schema import "
            "(@salesforce/schema) so the name carries the namespace."
        )
    for path, literal in stale:
        print(f"lwc-namespace-allowlist.txt: '{path}: {literal}' matches nothing; remove it.")
    if failures or stale or dynamic:
        print(
            f"check-lwc-namespace.py: FAILED, {len(failures)} literal(s), {len(stale)} stale entr(ies), "
            f"{len(dynamic)} dynamic c/ import(s)."
        )
        return 1
    print("check-lwc-namespace.py: OK")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

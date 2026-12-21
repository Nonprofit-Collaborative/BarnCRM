#!/usr/bin/env python3
"""Fails when a risky entry point (@AuraEnabled method and the like) calls no permission guard.

An entry point is a method a person or another system can call directly: @AuraEnabled,
@InvocableMethod (a flow), a method of a @RestResource class (@HttpGet, @HttpPost and so on) and
any `global` method. It relies on Apex class access (permission sets) plus user-mode SOQL and
DML, which check-apex-access-modes.py enforces. A custom permission check is required only when
the method itself does something riskier:

    system mode      AccessLevel.SYSTEM_MODE, WITH SYSTEM_MODE, `as system`
    email            Messaging.
    callout          Http, HttpRequest
    bulk delete      Database.delete*, `delete` of a collection (a name ending in s, List,
                     Records, Ids), a call into a BulkDelete* service (not its constants)
    settings change  SettingsService, SettingStore, SettingsWriter, ModuleSettings save calls
    metadata deploy  Metadata.Operations.enqueueDeployment

Email, callouts, metadata deploys, system-mode writes and bulk deletes are also followed out of
the method: through same-class helpers and `Class.method(` calls into any
other packaged class, up to four levels, stopping at a method that calls a guard itself. So a
service that sends the email, makes the callout, writes in system mode or deletes in bulk counts
against the entry point that reaches it. A system-mode write is DML `as system` or a
`Database` DML method given AccessLevel.SYSTEM_MODE; a system-mode read and a settings change are
still found in the method's own body only.

Such a method must call a guard in its own body or in a same-class helper it calls (up to three
levels deep): FeatureManagement.checkPermission, BarnCRMPermissions.*, canManage*, canSave* or
canRun*. A require* or assert* helper counts only when it reaches one of those: it is followed
into its class (same-class or `Class.method(`), and from there through the methods it calls, up
to four levels. So a data check such as requireComplete or requireWithinLimits is not a guard.

A method that legitimately has none is listed in scripts/ci/auraenabled-guard-allowlist.txt as
`Class.method | reason` (the reason is mandatory). An entry fails once the method no longer
needs it (it is gone, not risky, or now guarded), so the list only shrinks.
"""

import glob
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apex_source import is_test_class, strip  # noqa: E402

ALLOWLIST = "scripts/ci/auraenabled-guard-allowlist.txt"
VENDORED = os.path.join("packages", "core", "main", "default", "classes", "vendor")
CLASS_NAME = re.compile(r"\bclass\s+(\w+)", re.I)
# The annotations that make a method an entry point; a `global` method is one too.
AURA = re.compile(r"@(?:AuraEnabled|InvocableMethod|Http(?:Get|Post|Put|Patch|Delete))\b[^\n]*", re.I)
GLOBAL = re.compile(r"^[ \t]*(?:@\w+(?:\([^)\n]*\))?[ \t]+)*(?:\w+[ \t]+)*?global\b", re.I)
# A method declaration: modifiers and annotations, a return type, the name, the parameters, `{`.
SIGNATURE = re.compile(
    r"^[ \t]*(?:@\w+(?:\([^)\n]*\))?[ \t]+)*(?:(?:private|public|global|protected|static|override|virtual)[ \t]+)+"
    r"[\w<>,.\[\]?]+(?:[ \t]*,[ \t]*[\w<>.\[\]?]+)*(?:[ \t]+(\w+))[ \t]*\([^)]*\)[ \t\n]*\{",
    re.M,
)

DEPLOY = re.compile(r"\bMetadata\s*\.\s*Operations\s*\.\s*enqueueDeployment\s*\(", re.I)
RISKS = [
    ("system mode", re.compile(r"\bAccessLevel\s*\.\s*SYSTEM_MODE\b|\bWITH\s+SYSTEM_MODE\b|\bas\s+system\b", re.I)),
    ("email", re.compile(r"\bMessaging\s*\.", re.I)),
    ("callout", re.compile(r"\bHttp(?:Request)?\b\s*(?:\(|\w)", re.I)),
    (
        "bulk delete",
        re.compile(
            r"\bDatabase\s*\.\s*delete\w*\s*\(|\bBulkDelete\w*\s*\.\s*\w+\s*\(|\bdelete\s+(?:as\s+\w+\s+)?\w*(?:s|List|Records|Ids)\s*;",
            re.I,
        ),
    ),
    (
        "settings change",
        re.compile(
            r"\b(?:SettingsService|SettingStore|SettingsWriter|ModuleSettings)\s*\.\s*"
            r"(?:save|set|put|update|upsert|write)\w*\s*\(",
            re.I,
        ),
    ),
    ("metadata deploy", DEPLOY),
]
GUARD = re.compile(
    r"\bcheckPermission\s*\(|\bBarnCRMPermissions\s*\.\s*\w+\s*\(|\bcanManage\w*\s*\(|"
    r"\bcanSave\w*\s*\(|\bcanRun\w*\s*\(",
    re.I,
)
# A require* or assert* call. It is a guard only when the method it names reaches a GUARD
# (helper_guarded).
HELPER_GUARD = re.compile(r"\b((?:require|assert)\w*)\s*\(", re.I)
QUALIFIER = re.compile(r"\b([A-Za-z_]\w*)\s*\.\s*$")
KEYWORDS = {"if", "for", "while", "switch", "catch", "return", "new", "else", "System", "Test"}
# Risks followed into the methods an @AuraEnabled method calls, and how deep.
FOLLOWED = ("email", "callout", "bulk delete", "metadata deploy")
SYSTEM_WRITE = re.compile(
    r"\b(?:insert|update|upsert|delete|undelete|merge)\s+as\s+system\b|"
    r"\bDatabase\s*\.\s*(?:insert|update|upsert|delete|undelete|merge)\w*\s*\([^;]*?\bAccessLevel\s*\.\s*SYSTEM_MODE\b",
    re.I,
)
# Classes not followed: ErrorLogWriter writes only Error_Log__c rows the package builds from a
# label or an exception message, and nearly every catch block reaches it.
NOT_FOLLOWED = {"ErrorLogWriter"}
LEVELS = 4
CALL = re.compile(r"\b([A-Za-z_]\w*)\s*\.\s*([A-Za-z_]\w*)\s*\(")


def read(path):
    with open(path, encoding="utf-8") as handle:
        return handle.read()


def body_end(text, open_at):
    """Index just past the brace that closes the one at open_at."""
    depth = 0
    for i in range(open_at, len(text)):
        if text[i] == "{":
            depth += 1
        elif text[i] == "}":
            depth -= 1
            if depth == 0:
                return i + 1
    return len(text)


def methods(text):
    """All methods of the source as {name: [body, ...]} (overloads kept), and the aura names."""
    found, aura = {}, set()
    for match in SIGNATURE.finditer(text):
        name = match.group(1)
        if name in KEYWORDS:
            continue
        open_at = match.end() - 1
        body = text[open_at : body_end(text, open_at)]
        found.setdefault(name, []).append(body)
        # An annotation sits in the lines just above, or on the signature line itself.
        above = text[max(0, match.start() - 300) : match.end()].split("\n")
        recent = []
        for line in reversed(above[:-1] if len(above) > 1 else above):
            if line.strip().startswith("@") or not line.strip():
                recent.append(line)
            else:
                break
        if AURA.search("\n".join(recent)) or AURA.search(match.group(0)) or GLOBAL.match(match.group(0)):
            aura.add(name)
    return found, aura


def risks_of(body):
    return [label for label, pattern in RISKS if pattern.search(body)]


def reaches_guard(index, cls, name, depth, seen=frozenset()):
    """True when a method, or a method it calls (up to `depth` levels), calls a GUARD."""
    if cls not in index or name not in index[cls] or (cls, name) in seen:
        return False
    for body in index[cls][name]:
        if GUARD.search(body):
            return True
        if depth == 0:
            continue
        for other, callee in sorted(callees(index, cls, body)):
            if reaches_guard(index, other, callee, depth - 1, seen | {(cls, name)}):
                return True
    return False


def helper_guarded(body, index, cls):
    """True when the body calls a require* or assert* helper that reaches a GUARD."""
    for match in HELPER_GUARD.finditer(body):
        qualifier = QUALIFIER.search(body[: match.start()])
        owner = cls if not qualifier or qualifier.group(1).lower() == "this" else qualifier.group(1)
        if reaches_guard(index, owner, match.group(1), LEVELS):
            return True
    return False


def guarded(body, index, cls, name, depth=3):
    """True when the body, or a same-class helper it calls (up to three levels), calls a guard."""
    if GUARD.search(body) or helper_guarded(body, index, cls):
        return True
    if depth == 0:
        return False
    for helper, bodies in index[cls].items():
        if helper == name or not re.search(r"\b" + re.escape(helper) + r"\s*\(", body):
            continue
        if any(guarded(other, index, cls, helper, depth - 1) for other in bodies):
            return True
    return False


def callees(index, cls, body):
    """The methods a body calls: same-class helpers, and `Class.method(` in another packaged class."""
    own = index[cls]
    found = {(cls, name) for name in own if re.search(r"(?<![.\w])" + re.escape(name) + r"\s*\(", body)}
    # A metadata deploy sits behind a same-class seam (`deployer.deploy(...)`, an inner class
    # that tests replace), so a call through a variable to a same-class method that deploys counts.
    for name in own:
        if re.search(r"(?<![\w])[a-z]\w*\s*\.\s*" + re.escape(name) + r"\s*\(", body) and any(
            DEPLOY.search(b) for b in own[name]
        ):
            found.add((cls, name))
    for other, name in CALL.findall(body):
        if other in index and name in index[other]:
            found.add((other, name))
    return found


def followed_labels(body):
    """The risks of a called method that count against the @AuraEnabled method reaching it."""
    labels = [label for label in risks_of(body) if label in FOLLOWED]
    if SYSTEM_WRITE.search(body):
        labels.append("system-mode write")
    return labels


def followed_risks(index, cls, body, depth, seen):
    """Risks reached from a body (followed_labels), as {risk: Class.method}, cut at a guarded method."""
    found = {}
    if depth == 0:
        return found
    for other, name in sorted(callees(index, cls, body)):
        if (other, name) in seen or other in NOT_FOLLOWED:
            continue
        for callee in index[other][name]:
            if guarded(callee, index, other, name):
                continue
            for label in followed_labels(callee):
                found.setdefault(label, f"{other}.{name}")
            for label, where in followed_risks(index, other, callee, depth - 1, seen | {(other, name)}).items():
                found.setdefault(label, where)
    return found


def read_allowlist():
    entries = {}
    if not os.path.exists(ALLOWLIST):
        return entries
    for number, line in enumerate(read(ALLOWLIST).splitlines(), 1):
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        name, _, reason = line.partition("|")
        entries[name.strip()] = (reason.strip(), number)
    return entries


def scan():
    flagged, risky_total = {}, 0
    names = set()
    index, classes = {}, []
    for path in sorted(glob.glob("packages/*/main/**/*.cls", recursive=True)):
        if VENDORED in path:
            continue
        raw = read(path)
        if is_test_class(raw):
            continue
        text = strip(raw)
        outer = CLASS_NAME.search(text)
        if not outer:
            continue
        all_methods, aura = methods(text)
        index[outer.group(1)] = all_methods
        classes.append((path, outer.group(1), aura))
    for path, cls, aura in classes:
        all_methods = index[cls]
        for name in aura:
            key = f"{cls}.{name}"
            names.add(key)
            for body in all_methods[name]:
                found = risks_of(body)
                for label, where in followed_risks(index, cls, body, LEVELS, {(cls, name)}).items():
                    if label not in found:
                        found.append(f"{label} in {where}")
                if found:
                    risky_total += 1
                    if not guarded(body, index, cls, name):
                        flagged[key] = (path, found)
    return flagged, names, risky_total


def main():
    flagged, names, risky_total = scan()
    allowed = read_allowlist()
    problems = []
    for key, (path, found) in sorted(flagged.items()):
        if key not in allowed:
            problems.append(
                f"{path}: entry point {key} does something risky ({', '.join(found)}) and calls no "
                "permission guard (FeatureManagement.checkPermission, BarnCRMPermissions.*, canManage*, "
                f"or a require* helper that reaches one). Add one, or list it in {ALLOWLIST} as "
                "'Class.method | reason'."
            )
    for key, (reason, number) in sorted(allowed.items()):
        if not reason:
            problems.append(f"{ALLOWLIST}:{number}: {key} needs a reason after '|'.")
        elif key not in names:
            problems.append(f"{ALLOWLIST}:{number}: {key} is not an entry point now; remove it.")
        elif key not in flagged:
            problems.append(f"{ALLOWLIST}:{number}: {key} is no longer flagged (guarded or not risky); remove it.")
    if problems:
        print("\n".join(problems))
        print(f"check-auraenabled-guards.py: FAILED, {len(problems)} problem(s).")
        return 1
    print(
        f"check-auraenabled-guards: {len(names)} entry points, {risky_total} risky, "
        f"{risky_total - len(flagged)} guarded, {len(flagged)} allowlisted."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())

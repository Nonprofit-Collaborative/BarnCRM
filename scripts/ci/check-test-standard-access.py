#!/usr/bin/env python3
"""Fails if StandardAccessNeeds does not mirror the standard access the permission sets declare.

A packaged permission set keeps only access to the package's own components. Salesforce drops
standard object permissions (Account, Contact, DuplicateRecordSet), standard field permissions
and user permissions (View Setup, Assign Permission Sets) from it at packaging time, without a
warning. In a customer org that installed the managed packages that access comes from the
org's own profiles and permission sets. The source permission sets keep those
entries, which a source install still uses.

So the Access page tells an admin which of them a person still lacks (StandardAccessCheck,
read from StandardAccessNeeds.GRANTS). And no Apex test relies on them: TestUsers puts every
test user on a profile that holds no BarnCRM permission and gives it the standard access of the
permission sets it holds from a permission set built inside the test, read from the same list.
This check keeps that list equal to the permission set XML of every package directory, so a
standard entry added to or removed from a set without regenerating the class fails here instead
of leaving admins with the wrong list and making tests pass in source orgs and fail in customer
orgs.

Each entry is one of:
  object:<Object>:<flags>   R read, C create, E edit, D delete, V view all, M modify all
  field:<Object.Field>:<flags>   R read, E edit
  user:<PermissionName>     an enabled user permission

Regenerate with:
  python3 scripts/ci/check-test-standard-access.py --print > <scratch file>
then copy the scratch file over the class.
"""

import glob
import json
import os
import sys
import xml.etree.ElementTree as ET

CLASS = "packages/core/main/default/classes/StandardAccessNeeds.cls"
SUFFIX = ".permissionset-meta.xml"
PRINT_WIDTH = 120
NS = "{http://soap.sforce.com/2006/04/metadata}"
OBJECT_FLAGS = [
    ("R", "allowRead"),
    ("C", "allowCreate"),
    ("E", "allowEdit"),
    ("D", "allowDelete"),
    ("V", "viewAllRecords"),
    ("M", "modifyAllRecords"),
]


def is_custom(name):
    """A component a package owns: custom objects and fields carry a double underscore."""
    return "__" in name


def enabled(element, tag):
    found = element.find(NS + tag)
    return found is not None and (found.text or "").strip() == "true"


def text(element, tag):
    found = element.find(NS + tag)
    return (found.text or "").strip() if found is not None else ""


def entries_from_xml(source):
    """The standard entries of one permission set's XML, in a stable order."""
    root = ET.fromstring(source)
    objects, fields, users = [], [], []
    for grant in root.findall(NS + "objectPermissions"):
        name = text(grant, "object")
        flags = "".join(letter for letter, tag in OBJECT_FLAGS if enabled(grant, tag))
        if name and not is_custom(name) and flags:
            objects.append("object:" + name + ":" + flags)
    for grant in root.findall(NS + "fieldPermissions"):
        name = text(grant, "field")
        object_name, _, field_name = name.partition(".")
        flags = ("R" if enabled(grant, "readable") else "") + ("E" if enabled(grant, "editable") else "")
        if field_name and not is_custom(object_name) and not is_custom(field_name) and flags:
            fields.append("field:" + name + ":" + flags)
    for grant in root.findall(NS + "userPermissions"):
        if enabled(grant, "enabled"):
            users.append("user:" + text(grant, "name"))
    return sorted(objects) + sorted(fields) + sorted(users)


def declared(root="."):
    """Every permission set of every package directory with at least one standard entry."""
    with open(os.path.join(root, "sfdx-project.json"), encoding="utf-8") as handle:
        directories = [entry["path"] for entry in json.load(handle)["packageDirectories"]]
    grants = {}
    for directory in directories:
        pattern = os.path.join(root, directory, "**", "*" + SUFFIX)
        for path in glob.glob(pattern, recursive=True):
            with open(path, encoding="utf-8") as handle:
                entries = entries_from_xml(handle.read())
            if entries:
                grants[os.path.basename(path)[: -len(SUFFIX)]] = entries
    return dict(sorted(grants.items()))


def render(grants):
    lines = [
        "/**",
        " * The standard access each BarnCRM permission set declares: standard object permissions,",
        " * standard field permissions and user permissions, by the set's bare API name.",
        " *",
        " * Salesforce drops these from a packaged permission set, so in a customer org they come from",
        " * the org's own profiles and permission sets. `StandardAccessCheck` tells an admin which of",
        " * them a person lacks, and docs/admin-guide/access.md lists the same needs. TestUsers gives a",
        " * test user the entries of the sets it holds from a permission set built inside the test, so a",
        " * test passes the same way in a source org and in a customer org. Entries:",
        " * object:<Object>:<flags> (R read, C create, E edit, D delete, V view all, M modify all),",
        " * field:<Object.Field>:<flags> (R read, E edit), user:<PermissionName>.",
        " *",
        " * Generated by scripts/ci/check-test-standard-access.py --print, which also fails CI when",
        " * this list and the permission set XML differ. Do not edit by hand.",
        " */",
        "public with sharing class StandardAccessNeeds {",
        "\tpublic static final Map<String, List<String>> GRANTS = new Map<String, List<String>>{",
    ]
    names = list(grants)
    for index, name in enumerate(names):
        comma = "," if index < len(names) - 1 else ""
        quoted = ["'" + entry + "'" for entry in grants[name]]
        # One line when it fits, as Prettier writes it (print width 120, a tab counts 4).
        single = "\t\t'" + name + "' => new List<String>{ " + ", ".join(quoted) + " }" + comma
        if len(single.expandtabs(4)) <= PRINT_WIDTH:
            lines.append(single)
            continue
        lines.append("\t\t'" + name + "' => new List<String>{")
        for position, entry in enumerate(quoted):
            lines.append("\t\t\t" + entry + ("," if position < len(quoted) - 1 else ""))
        lines.append("\t\t}" + comma)
    lines += ["\t};", "}", ""]
    return "\n".join(lines)


def main():
    grants = declared()
    expected = render(grants)
    if "--print" in sys.argv[1:]:
        sys.stdout.write(expected)
        return 0
    try:
        with open(CLASS, encoding="utf-8") as handle:
            actual = handle.read()
    except FileNotFoundError:
        actual = ""
    if actual != expected:
        print(
            CLASS + ": does not mirror the standard access the permission sets declare ("
            + str(len(grants)) + " sets with standard entries). Regenerate it with --print (see"
            " this script's docstring)."
        )
        print("check-test-standard-access.py: FAILED")
        return 1
    print("check-test-standard-access.py: OK, " + str(len(grants)) + " permission sets")
    return 0


if __name__ == "__main__":
    sys.exit(main())

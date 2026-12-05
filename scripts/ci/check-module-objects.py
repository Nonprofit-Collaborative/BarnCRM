#!/usr/bin/env python3
"""Checks that the Module Manager's uninstall report names every object a module owns.

The report tells an administrator how many records uninstalling a module would delete.
Core cannot see a module's schema, so `ModuleManagerService.ownedObjects` lists each module's
objects by name. A module that gains an object and is not added there makes the report say
less than the uninstall deletes, and nothing else would notice.

A module owns an object when its package ships the object's own `.object-meta.xml`. Custom
settings and custom metadata types are left out: they hold configuration, not records an
administrator would miss. Folders that only add fields to another package's object are not
owned. A module the list does not name is skipped.

A module's package folder is its catalog row's `Package_Folder__c` (its key in lower case when
it has no row). Several modules may share one folder (one package holding several areas): then
each object the folder ships must be listed under one of them, and each listed object must be
shipped by that folder.
"""

import glob
import os
import re
import sys

SERVICE = "packages/core/main/default/classes/ModuleManagerService.cls"
CATALOG = "packages/core/main/default/customMetadata/BarnCRM_Module.{}.md-meta.xml"


def folder_of(module):
    path = CATALOG.format(module)
    if os.path.exists(path):
        text = open(path, encoding="utf-8").read()
        found = re.search(
            r"<field>Package_Folder__c</field>\s*<value[^>]*>([^<]+)</value>", text
        )
        if found:
            return found.group(1).strip()
    return module.lower()


def listed():
    text = open(SERVICE, encoding="utf-8").read()
    block = text[text.index("ownedObjects") :]
    block = block[: block.index("};") + 2]
    modules = {}
    for name, body in re.findall(r"'(\w+)'\s*=>\s*new List<String>\{(.*?)\}", block, re.DOTALL):
        modules[name] = set(re.findall(r"'(\w+)'", body))
    for name in re.findall(r"'(\w+)'\s*=>\s*new List<String>\(\)", block):
        modules[name] = set()
    return modules


def owned(folder):
    found = set()
    pattern = os.path.join("packages", folder, "main/default/objects/*/*.object-meta.xml")
    for path in glob.glob(pattern):
        name = os.path.basename(os.path.dirname(path))
        if not name.endswith("__c"):
            continue
        if "<customSettingsType>" in open(path, encoding="utf-8").read():
            continue
        found.add(name)
    return found


def main():
    problems = []
    modules = listed()
    if not modules:
        problems.append(f"{SERVICE}: ownedObjects not found")
    by_folder = {}
    for module, names in sorted(modules.items()):
        by_folder.setdefault(folder_of(module), {})[module] = names
    for folder, members in sorted(by_folder.items()):
        shipped = owned(folder)
        listed_here = set().union(*members.values())
        for missing in sorted(shipped - listed_here):
            problems.append(f"{folder}: ships {missing}, which the uninstall report does not count")
        for module, names in sorted(members.items()):
            for extra in sorted(names - shipped):
                problems.append(f"{module}: the uninstall report counts {extra}, which packages/{folder} does not ship")
    for problem in problems:
        print(problem)
    if problems:
        print(f"check-module-objects.py: FAILED, {len(problems)} problem(s) above")
        return 1
    print(f"check-module-objects.py: OK, {len(modules)} modules list exactly the objects they own")
    return 0


if __name__ == "__main__":
    sys.exit(main())

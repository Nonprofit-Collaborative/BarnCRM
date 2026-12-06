#!/usr/bin/env python3
"""Fails if a permission set outside Core is named like one of Core's own (`BarnCRM_...`).

Core treats the `BarnCRM_` prefix as its own (TabAccessService refuses to give such a set from
a module sync), so a module set with that prefix makes the module's access sync throw in every
org. Module sets use the module's name.
"""

import glob
import os
import sys

SUFFIX = ".permissionset-meta.xml"


def module_sets_named_like_core():
    found = []
    for path in glob.glob(os.path.join("packages", "*", "**", "*" + SUFFIX), recursive=True):
        package = path.split(os.sep)[1]
        name = os.path.basename(path)[: -len(SUFFIX)]
        if package != "core" and name.lower().startswith("barncrm_"):
            found.append(path)
    return sorted(found)


def main():
    misnamed = module_sets_named_like_core()
    if misnamed:
        for path in misnamed:
            print(path + ": a module permission set must not start with BarnCRM_ (Core's own sets do).")
        print("check-shipped-permission-sets.py: FAILED")
        return 1
    print("check-shipped-permission-sets.py: OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())

#!/usr/bin/env python3
"""Fails when a component imports an Apex method from a class in another package.

A package version build refuses it ("Apex action method ... with public access modifier must
be in the same package with caller"), even when both packages share the namespace, and an
@AuraEnabled method cannot be @NamespaceAccessible. Jest, the org gates and an unpackaged
deploy all pass, so only a version build showed it (Advanced Reporting, 2026-12-01).

The component calls a method of a class in its own package instead, which calls a
@NamespaceAccessible method of the other package (QueryFieldCatalog.objectInfo,
ImportController.batch). Tests are left out: a Jest mock may name any class.
"""

import glob
import json
import os
import re
import sys

IMPORT = re.compile(r"@salesforce/apex/(?:\w+\.)?(\w+)\.(\w+)")


def packages():
    with open("sfdx-project.json", encoding="utf-8") as f:
        project = json.load(f)
    return [d["path"] for d in project["packageDirectories"] if d.get("package")]


def main():
    paths = packages()
    owner = {}
    for path in paths:
        for f in glob.glob(os.path.join(path, "**", "classes", "*.cls"), recursive=True):
            owner[os.path.basename(f)[:-4]] = path
    problems = []
    for path in paths:
        sources = glob.glob(os.path.join(path, "**", "lwc", "**", "*.js"), recursive=True)
        sources += glob.glob(os.path.join(path, "**", "aura", "**", "*.js"), recursive=True)
        sources += glob.glob(os.path.join(path, "**", "aura", "**", "*.cmp"), recursive=True)
        for f in sorted(sources):
            if "__tests__" in f.split(os.sep):
                continue
            with open(f, encoding="utf-8") as source:
                text = source.read()
            for cls, method in IMPORT.findall(text):
                home = owner.get(cls)
                if home and home != path:
                    problems.append(f"{f}: imports {cls}.{method}, which is in {home}")
    for problem in problems:
        print(problem)
    if problems:
        print(
            f"{len(problems)} import(s) of Apex in another package: call a method of a class in the"
            " component's own package, which calls a @NamespaceAccessible method of the other."
        )
        return 1
    print(f"Every component in {len(paths)} packages calls Apex in its own package.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

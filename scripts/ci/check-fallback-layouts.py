#!/usr/bin/env python3
"""Fails on a custom object with a tab but no fallback page layout.

Every object ships one minimal page layout, holding the fields a user enters, which the
New and Edit windows still read and which an org that assigns its own record page falls back to.
An installed object with no packaged layout shows whatever the platform generates, which may
leave a user unable to enter a field. Every `tabs/X__c.tab-meta.xml` needs a
`layouts/X__c-*.layout-meta.xml` in the same package.
"""

import glob
import os
import sys


def main():
    problems = []
    for tab in sorted(glob.glob("packages/*/main/default/tabs/*__c.tab-meta.xml")):
        base = os.path.dirname(os.path.dirname(tab))
        obj = os.path.basename(tab)[: -len(".tab-meta.xml")]
        if not glob.glob(f"{base}/layouts/{obj}-*.layout-meta.xml"):
            problems.append(f"{tab}: no fallback page layout for {obj}")
    for p in problems:
        print(p)
    if problems:
        print(f"{len(problems)} problem(s). Add layouts/{{Object}}-{{Label}} Layout.layout-meta.xml with the fields a user enters.")
        return 1
    print("Every tabbed custom object has a fallback page layout.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

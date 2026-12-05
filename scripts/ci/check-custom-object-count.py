#!/usr/bin/env python3
"""Fails when the full suite defines 200 or more custom objects and settings; warns from 190.

An Enterprise Edition org allows 200 custom objects, and custom settings count against that
limit (`scripts/org/install-precheck.py` applies the same number to a live org). The suite
reached 201 once, and only a live deploy noticed. Every `X__c` folder under
`packages/*/main/default/objects` counts once by name, so a module that adds fields to a Core
object is not counted twice. Custom metadata types (`__mdt`), platform events (`__e`) and big
objects (`__b`) have their own limits and are not counted here. The per-package counts are
printed so a branch can see where the room went.
"""

import glob
import os
import sys

LIMIT = 200
WARN_AT = 190


def count(paths):
    """({object name: first package}, {package: how many it defines first}) from object folders."""
    owner = {}
    for p in sorted(paths):
        name = os.path.basename(p)
        if name.endswith("__c") and name not in owner:
            owner[name] = p.replace("\\", "/").split("/")[1]
    per_package = {}
    for pkg in owner.values():
        per_package[pkg] = per_package.get(pkg, 0) + 1
    return owner, per_package


def main():
    owner, per_package = count(glob.glob("packages/*/main/default/objects/*"))
    total = len(owner)
    detail = ", ".join(f"{k} {v}" for k, v in sorted(per_package.items(), key=lambda kv: (-kv[1], kv[0])))
    print(f"{total} custom objects and settings (limit {LIMIT}, warning at {WARN_AT}): {detail}")
    if total >= LIMIT:
        print(f"check-custom-object-count.py: FAILED, the full suite cannot deploy to an Enterprise org at {total}.", file=sys.stderr)
        return 1
    if total >= WARN_AT:
        print(f"WARNING: {LIMIT - total} custom objects of room left.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

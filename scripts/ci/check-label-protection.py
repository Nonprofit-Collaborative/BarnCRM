#!/usr/bin/env python3
"""Fails on a custom label that is `<protected>false</protected>` but that no other package uses.

In a managed package an unprotected label can be referenced by subscriber formulas, flows, Apex
and Visualforce (`$Label.barn__X`), so each one becomes public API that cannot be renamed or
deleted later. A label is unprotected only when another BarnCRM package reads it (that is what
`check-namespace-readiness.py` item 2 requires); every other label stays protected, which is the
default when `<protected>` is omitted or true.

A label counts as used by another package when its name appears as a word in any file of that
package (Apex, LWC, flows, metadata, tests), so a dynamic or unusual reference is never missed.
The reverse (a cross-package label that is protected) is `check-namespace-readiness.py`'s job.
"""

import glob
import os
import re
import sys


def package_of(path):
    return path.replace("\\", "/").split("/")[1]


def read_labels(path, text):
    """[(name, protected)] for the labels in one .labels-meta.xml file."""
    out = []
    for block in re.findall(r"<labels>(.*?)</labels>", text, re.DOTALL):
        name = re.search(r"<fullName>\s*(\w+)\s*</fullName>", block)
        prot = re.search(r"<protected>\s*(\w+)\s*</protected>", block)
        if name:
            out.append((name.group(1), not prot or prot.group(1) != "false"))
    return out


def check(sources):
    """[(path, name)] for each unprotected label no other package uses; sources is {path: text}."""
    words = {}  # package -> set of words in its non-label files
    unprotected = []  # (path, package, name)
    for path, text in sources.items():
        pkg = package_of(path)
        if path.endswith(".labels-meta.xml"):
            unprotected += [(path, pkg, n) for n, protected in read_labels(path, text) if not protected]
        else:
            words.setdefault(pkg, set()).update(re.findall(r"\w+", text))
    problems = []
    for path, pkg, name in unprotected:
        if not any(name in w for other, w in words.items() if other != pkg):
            problems.append((path, name))
    return sorted(problems)


def main():
    sources = {}
    for p in glob.glob("packages/*/**/*", recursive=True):
        if not os.path.isfile(p) or "/node_modules/" in p or p.endswith((".png", ".jpg", ".gif", ".zip", ".woff", ".woff2")):
            continue
        try:
            with open(p, encoding="utf-8") as f:
                sources[p.replace(os.sep, "/")] = f.read()
        except UnicodeDecodeError:
            continue
    problems = check(sources)
    for path, name in problems:
        print(f"{path}: label {name} is protected=false but no other package uses it; set protected true")
    if problems:
        print(f"{len(problems)} problem(s). See the docstring of {os.path.basename(__file__)}.")
        return 1
    print("Every unprotected custom label is used by another package.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

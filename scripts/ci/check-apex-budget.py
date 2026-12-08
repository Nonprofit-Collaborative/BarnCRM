#!/usr/bin/env python3
"""Keeps BarnCRM's Apex inside the platform's size limits.

Salesforce allows 6,000,000 characters of Apex per org (Apex Developer Guide, Execution
Governors and Limits, Size-Specific Apex Limits). Comments, @IsTest classes and code in managed
packages do not count, so an org that installs the managed packages spends none of its own
limit on BarnCRM. The limit still applies wherever BarnCRM is deployed as source or installed
unmanaged: every development, test and QA org and sandbox this repository deploys to. There
every non-test class and trigger counts, beside the org's own code. CI runs on scratch orgs,
whose limit is 10,000,000, so no org test notices growth.

Two limits fail the check (owner decision, 2026-12-08, in place of per-package caps):
- the full suite (Core and every module together) over ORG_LIMIT (6,000,000), measured as an
  org counts it: every character of a non-test class or trigger except comments, after the
  indentation strip below (ApexClass.LengthWithoutComments);
- one class or trigger over CLASS_LIMIT (1,000,000 characters of its source file, comments
  included, the conservative reading of the platform's per-class limit).
Above WARN_AT (5,000,000) the check passes with a warning, so growth toward the org limit is
seen before it fails.

Deploys and package builds strip the leading indentation of every class and trigger
(scripts/packaging/strip-apex-indent.py), so the full-suite measure is the stripped size; the
raw size of the repository source is printed beside it. Setting STRIP_APEX_INDENT=0 deploys
the raw source, which an org counts about 8 percent larger.

    python3 scripts/ci/check-apex-budget.py            the check
    python3 scripts/ci/check-apex-budget.py --report   sizes per package, largest classes

scripts/org/install-precheck.py reads package_sizes() to compare an org's room with what
the chosen modules need.
"""

import importlib.util
import json
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apex_source import is_test_class, without_comments  # noqa: E402

_spec = importlib.util.spec_from_file_location(
    "strip_apex_indent",
    os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "packaging", "strip-apex-indent.py"),
)
_strip = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_strip)
strip_indent = _strip.strip_indent

ORG_LIMIT = 6_000_000
WARN_AT = 5_000_000
CLASS_LIMIT = 1_000_000


def repo_root():
    return subprocess.run(
        ["git", "rev-parse", "--show-toplevel"], capture_output=True, text=True, check=True
    ).stdout.strip()


def package_dirs(root):
    """{short name: path} for every package directory, in sfdx-project.json order."""
    with open(os.path.join(root, "sfdx-project.json"), encoding="utf-8") as handle:
        project = json.load(handle)
    return {os.path.basename(entry["path"]): entry["path"] for entry in project["packageDirectories"]}


def apex_files(root, path):
    out = subprocess.run(
        ["git", "ls-files", "--", f"{path}/*.cls", f"{path}/*.trigger"],
        cwd=root, capture_output=True, text=True, check=True,
    ).stdout
    return [f for f in out.splitlines() if f]


def package_sizes(root=None):
    """{package: {"size", "raw", "classes", "files"}} for non-test Apex, comments removed.

    "size" and "classes" are what an org counts: the Apex as deploy and package builds send it,
    with leading indentation stripped (scripts/packaging/strip-apex-indent.py). "raw" is
    the repository source as formatted, which is what an org counts when STRIP_APEX_INDENT=0.
    "files" is each class or trigger's whole source length, comments and tests included, for
    the per-class limit.
    """
    root = root or repo_root()
    sizes = {}
    for package, path in package_dirs(root).items():
        classes, files, raw = {}, {}, 0
        for rel in apex_files(root, path):
            with open(os.path.join(root, rel), encoding="utf-8") as handle:
                source = handle.read()
            files[rel] = len(source)
            if rel.endswith(".cls") and is_test_class(source):
                continue
            raw += len(without_comments(source))
            classes[os.path.splitext(os.path.basename(rel))[0]] = len(without_comments(strip_indent(source)))
        sizes[package] = {"size": sum(classes.values()), "raw": raw, "classes": classes, "files": files}
    return sizes


def percent(chars):
    return f"{100 * chars / ORG_LIMIT:.0f}%"


def report(sizes):
    total = sum(s["size"] for s in sizes.values())
    raw_total = sum(s["raw"] for s in sizes.values())
    print("stripped = what an org counts (indentation removed at deploy); raw = repository source")
    for package, data in sizes.items():
        print(f"{package:12} {data['size']:>10,} stripped  {percent(data['size']):>4}  raw {data['raw']:>10,}")
    print(f"{'full suite':12} {total:>10,} stripped  {percent(total):>4}  raw {raw_total:>10,}  of {ORG_LIMIT:,}")
    largest = sorted(((c, n) for d in sizes.values() for n, c in d["classes"].items()), reverse=True)
    print("largest: " + ", ".join(f"{n} {c:,}" for c, n in largest[:10]))


def main(argv):
    sizes = package_sizes()
    if "--report" in argv:
        report(sizes)
        return 0
    problems = []
    total = sum(s["size"] for s in sizes.values())
    raw_total = sum(s["raw"] for s in sizes.values())
    if total > ORG_LIMIT:
        problems.append(
            f"full suite: {total:,} characters of non-test Apex, over the org limit of"
            f" {ORG_LIMIT:,} by {total - ORG_LIMIT:,}. Core and every module must fit one"
            " development org. Trim before adding."
        )
    for data in sizes.values():
        for rel, length in data["files"].items():
            if length > CLASS_LIMIT:
                problems.append(
                    f"{rel}: {length:,} characters, over the platform's per-class limit of"
                    f" {CLASS_LIMIT:,}. Split the class."
                )
    for problem in problems:
        print(problem, file=sys.stderr)
    if problems:
        print(f"check-apex-budget.py: FAILED, {len(problems)} problem(s) above", file=sys.stderr)
        return 1
    if total > WARN_AT:
        print(
            f"check-apex-budget.py: WARNING, full suite {total:,} characters stripped, over"
            f" {WARN_AT:,} and {ORG_LIMIT - total:,} under the org limit of {ORG_LIMIT:,}"
        )
    print(f"check-apex-budget.py: OK, full suite {total:,} characters stripped ({percent(total)} of"
          f" {ORG_LIMIT:,}; {raw_total:,} raw), every class under {CLASS_LIMIT:,}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

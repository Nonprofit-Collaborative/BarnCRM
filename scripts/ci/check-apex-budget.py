#!/usr/bin/env python3
"""Keeps each package's Apex code size under a budget.

Salesforce allows 6,000,000 characters of Apex per org (Apex Developer Guide, Size-Specific
Apex Limits; raisable by a support case). Comments, @IsTest classes and code in managed
packages do not count, so an org that installs the managed packages (namespace `barn`) spends none of its own limit on BarnCRM. The budget still matters wherever BarnCRM is
deployed as source with no namespace: every development, test and QA org and
sandbox this repository deploys to, and any organization that installs from source instead of
the managed packages. There every non-test class and trigger counts, beside the org's own code.
On 2026-11-04 the full suite measured 4,280,027 characters (71%), and one landing batch had
added 12.5%: an org with about 1.7M characters of its own Apex could no longer take it. The caps also keep growth a deliberate choice for the managed
path, whose packages must still build and install together. CI runs on scratch orgs, whose
limit is 10,000,000, so no org test notices growth.

Size is measured the way the org measures it (ApexClass.LengthWithoutComments): every
character of a non-test class or trigger except comments. A long-lived test org agreed within 2%.

Deploys and package builds strip the leading indentation of every class and trigger (scripts/packaging/strip-apex-indent.py), so the measure, the caps and the
targets below are the stripped size, which is what an org counts; the raw size of the
repository source is printed beside it. Setting STRIP_APEX_INDENT=0 deploys the raw source,
which an org counts about 8 percent larger.

CAPS is a ceiling per package a little above its measured size, so every addition is a
choice: raise a cap only in the pull request that needs it, and say why. TARGET is where the
trim pass should take the full suite (Core and every module in one org, 5, 000, 000) and
Core (2,000,000); the check passes either way and says the distance. FULL_SUITE_CEILING
(5,600,000) fails the check, leaving a development org at least 400,000 characters of its own.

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
CAPS = {
    # Every number below is the stripped measure (indentation removed at deploy) plus a margin
    # of about 0.1 to 2 percent, set when the package last grew or shrank.
    # Core holds the platform: settings, Error Log, Org Checkup (runner, checks, fixes and
    # the Org Checkup page's controller), Sample Data (the loader, its stages, selector and
    # controller), Automation Control, namespace readiness helpers, bulk
    # delete and Archive by Query, and the extension seams the modules plug into. Governance
    # Hub (boards, policies, compliance, agreements and the GDPR set) is a Core feature, off
    # until turned on. Rollup Builder (the rollup engine, NPSP customizable rollup import, the
    # large parent throttle, the processor request stamp and the nightly batch) is a Core tool,
    # on by default. Payments (checkout, receiver, processing, Org Checkup, the Payments Setup
    # page, Stripe subscriptions and Update Card, PayPal one-time orders, sharing through a
    # group and a Queue Key on Payment_Event__c) is a Core tool shown once a module that charges
    # is installed. Those two put Core above its 2,000,000 target; the cap is their combined
    # measured size plus about 1,000. Optional pieces (Admin and Data Management) live in their
    # own packages. A component may call only Apex in its own package,
    # so Core carries @NamespaceAccessible twins of the calls other packages' components make
    # into Core. The access sync walks every module as one chained job, so the nightly run's
    # access step queues one job, and switch jobs start once their settings save is in effect.
    "core": 2_333_300,
    # Nonprofit: six areas in one package.
    # Fundraising: gifts, commitments, pledges, donor levels and the nightly donor pass, Edit
    # Funds, Quick Gift Entry, Giving at a Glance, Thank-Yous, the Ask Pipeline, donation pages
    # and portal payments, plus the gift mirrors, Campaign sync, the inbound gift API, the
    # accounting export, the gift kits, the Nonprofit Cloud relations kit and the household drift report.
    # Volunteers: Log Hours, Create Shifts Now, letters, the shift waitlist, groups and standing
    # sign-ups, the thank-you run, the minors check, public shift pages, shift and profile
    # forms, and sample volunteer profiles.
    # Programs: the Record Service action, repeating session schedules, program capacity and
    # the waitlist.
    # Logic models: the assumption evidence log, evidence on each arrow and the PDF method.
    # Grants: grant management with the Grant Finder, checklists, documents, budget lines and
    # renewals, Undo for Mark Received and Mark Submitted, and the award period.
    # Scholarships and Outbound Grants: reviews, awards, form intake, portal actions, reminders,
    # the payment rule and the page controller, plus the review and requirement DTOs.
    # Fundraising Settings, money from other modules as gifts, Grants Home setup tiles.
    "nonprofit": 1_380_000,
    # Forms and Portals. Forms: the engine and builder, submit service, server rules, thin
    # controllers, public forms (guest intake, allowlist, processor, REST), files and save for
    # later, save-for-later caps, and the guard that lets only a Forms administrator delete a
    # form with submissions. Portal Builder: sign-in, sessions, template checks and the
    # person-scoped portal API (the API is the security boundary, so every check stays in Apex).
    "forms": 144_100,
    # Event Management: events, tickets, agenda and speakers, registration, seating, badges,
    # surveys, calendar, public pages, paid registration through Payments, proposal scoring,
    # budget, venue and room fills and the speaker checklist, and paid tickets told to
    # Fundraising as gifts. The payment listener applies a whole run of payments at once (one
    # query per object), which keeps 50 abandoned checkouts inside the SOQL limit.
    "events": 179_000,
    # Memberships: terms, renewals, the nightly run, payment links, the Essentials kit, portal
    # and erasure seams, and online dues told to Fundraising as gifts.
    "memberships": 38_800,
    # Project Management: access sync, post-install, health, templates, reporting and the page
    # controller, the PSA model (rates, entry handler, timesheet and approvals, staffing,
    # billing, Pay Online through Payments, financials and recognized revenue), and requests
    # and issues.
    "projects": 114_800,
    # BarnCRM Integration Builder: Connections on External and Named Credentials, recipes and runs, flow
    # actions, the recipe clock (lane heartbeat, Schedule and Record Change triggers, retries
    # with backoff and auto-pause), Load Rows with an Import Template, webhooks in and out, the
    # App Poll trigger, the erasure path, the backup destination and storage services, and the
    # full administrator check. Its object names (Integration_Builder_Recipe__c and the rest)
    # match the product's labels.
    "connector": 272_000,
    # Admin and Data Management: Org Optimizer (the page's badge controller, every section's
    # controllers and services, the archive and backup chains, the archive viewer and restore,
    # similar-name pairing, Auto-Merge and Merge Records); Advanced Reporting (one query service
    # allow-listed by describe, user mode, binds only); Address Verification (the Smarty
    # lookups, the handler, the job, the setup page controller and Org Checkup); the Migration
    # Assistant (kits, runs, the staging job) and the NPSP and Nonprofit Cloud household
    # adoption and undo, with the Nonprofit Cloud household source beside them (so the
    # conversion needs no BarnCRM Nonprofit); each area's post-install; Org Optimizer's storage
    # and unused setup findings in Org Checkup. Its help text now reads from its own catalog
    # (BarnHelp_AdminData), so each of about 480 calls names 'AdminData' instead of 'Core'.
    "admindata": 384_500,
}
# Full suite means Core and every module in one development org. The target is
# informational; the ceiling fails the check.
TARGET = {"full suite": 5_000_000, "core": 2_000_000}
FULL_SUITE_CEILING = 5_600_000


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
    """{package: {"size", "raw", "classes"}} for non-test Apex, comments removed.

    "size" and "classes" are what an org counts: the Apex as deploy and package builds send it,
    with leading indentation stripped (scripts/packaging/strip-apex-indent.py). "raw" is
    the repository source as formatted, which is what an org counts when STRIP_APEX_INDENT=0.
    """
    root = root or repo_root()
    sizes = {}
    for package, path in package_dirs(root).items():
        classes, raw = {}, 0
        for rel in apex_files(root, path):
            with open(os.path.join(root, rel), encoding="utf-8") as handle:
                source = handle.read()
            if rel.endswith(".cls") and is_test_class(source):
                continue
            raw += len(without_comments(source))
            classes[os.path.splitext(os.path.basename(rel))[0]] = len(without_comments(strip_indent(source)))
        sizes[package] = {"size": sum(classes.values()), "raw": raw, "classes": classes}
    return sizes


def percent(chars):
    return f"{100 * chars / ORG_LIMIT:.0f}%"


def report(sizes):
    total = sum(s["size"] for s in sizes.values())
    raw_total = sum(s["raw"] for s in sizes.values())
    print("stripped = what an org counts (indentation removed at deploy); raw = repository source")
    for package, data in sizes.items():
        cap = CAPS.get(package)
        tail = f"cap {cap:,}" if cap else "no cap"
        print(f"{package:12} {data['size']:>10,} stripped  {percent(data['size']):>4}  raw {data['raw']:>10,}  {tail}")
    print(f"{'full suite':12} {total:>10,} stripped  {percent(total):>4}  raw {raw_total:>10,}  of {ORG_LIMIT:,}")
    largest = sorted(((c, n) for d in sizes.values() for n, c in d["classes"].items()), reverse=True)
    print("largest: " + ", ".join(f"{n} {c:,}" for c, n in largest[:10]))


def main(argv):
    sizes = package_sizes()
    if "--report" in argv:
        report(sizes)
        return 0
    problems = []
    full_total = sum(s["size"] for s in sizes.values())
    if full_total > FULL_SUITE_CEILING:
        problems.append(
            f"full suite: {full_total:,} characters of non-test Apex, over the ceiling of"
            f" {FULL_SUITE_CEILING:,} by {full_total - FULL_SUITE_CEILING:,}. Core and every"
            " module must fit one development org. Trim before adding."
        )
    for package, data in sizes.items():
        cap = CAPS.get(package)
        if cap is None:
            problems.append(
                f"{package}: no Apex budget. Add it to CAPS in scripts/ci/check-apex-budget.py"
                f" (measured {data['size']:,} characters)."
            )
        elif data["size"] > cap:
            problems.append(
                f"{package}: {data['size']:,} characters of non-test Apex, over its budget of"
                f" {cap:,} by {data['size'] - cap:,}. The org limit is {ORG_LIMIT:,} for the"
                " org's own code and every BarnCRM package together. Trim, or raise the cap in"
                " this pull request and say why."
            )
    for problem in problems:
        print(problem, file=sys.stderr)
    if problems:
        print(f"check-apex-budget.py: FAILED, {len(problems)} problem(s) above", file=sys.stderr)
        return 1
    total = sum(s["size"] for s in sizes.values())
    raw_total = sum(s["raw"] for s in sizes.values())
    notes = []
    for name, value in (("full suite", total), ("core", sizes.get("core", {}).get("size", 0))):
        if value > TARGET[name]:
            notes.append(f"{name} {value - TARGET[name]:,} over its target of {TARGET[name]:,}")
        else:
            notes.append(f"{name} {TARGET[name] - value:,} under its target of {TARGET[name]:,}")
    note = f"; {', '.join(notes)}" if notes else ""
    print(f"check-apex-budget.py: OK, full suite {total:,} characters stripped ({percent(total)} of"
          f" {ORG_LIMIT:,}; {raw_total:,} raw), every package under its cap{note}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

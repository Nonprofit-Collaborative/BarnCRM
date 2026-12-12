#!/usr/bin/env python3
"""Fails when a packaged page layout lists the standard Log a Call, New Task or New Event action.

A managed package whose layout names one of the global actions LogACall, NewTask or NewEvent
fails every install into an org without the package's namespace ("In field: QuickAction - no
QuickAction named LogACall found"; Salesforce known issues a028c00000gAxUgAAK and
a028c00000qPwxgAAC). So no layout ships them: Core adds them in the
customer's org through the Apex Metadata API (LayoutActivityActions), from Turn On BarnCRM and
from Org Checkup's fix, and each module lists its own layouts in its catalog row's
(BarnCRM_Module__mdt) Activity_Layouts__c. Both platformActionList items and quickActionList items are checked.
"""

import glob
import re
import sys

ACTIONS = ("LogACall", "NewTask", "NewEvent")
ITEM = re.compile(
    r"<(actionName|quickActionName)>\s*(" + "|".join(ACTIONS) + r")\s*</\1>"
)


def check_sources(sources):
    """sources: {path: layout XML}. Returns a list of problems."""
    problems = []
    for path, text in sorted(sources.items()):
        for number, line in enumerate(text.split("\n"), 1):
            match = ITEM.search(line)
            if match:
                problems.append(
                    f"{path}:{number}: lists the standard {match.group(2)} action, which fails a "
                    "managed install into an org without the namespace"
                )
    return problems


def main():
    sources = {}
    for path in glob.glob("packages/*/main/default/layouts/*.layout-meta.xml"):
        with open(path, encoding="utf-8") as handle:
            sources[path] = handle.read()
    problems = check_sources(sources)
    for problem in problems:
        print(problem)
    if problems:
        print(
            f"{len(problems)} problem(s). Leave LogACall, NewTask and NewEvent off packaged layouts: "
            "list the layout in its module's catalog row (Activity_Layouts__c) and Core adds "
            "them after install."
        )
        return 1
    print(f"No packaged layout lists a standard activity action ({len(sources)} checked).")
    return 0


if __name__ == "__main__":
    sys.exit(main())

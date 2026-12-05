#!/usr/bin/env python3
"""Checks that every switchable Core automation has a Flow template or a written reason.

Customization is "switch ours off, run yours": each switchable automation has
a Flow template a customer can Save As and own. Some automations cannot be copied into a
flow faithfully, and for those the admin guide page says why. Nothing else notices when a new
automation ships with neither, so this check does.

For each Core Automation Registry row that is not marked Always Runs, one of these holds:

- a flow named Template_<registry DeveloperName> ships in Core, or
- the admin guide page docs/admin-guide/flow-templates.md has a table row whose first cell
  is the registry row's label and whose second cell starts with "None".

And every Template_*.flow-meta.xml in Core:

- is marked as a template (isTemplate true) and is not active (status Draft), because a
  template that runs would do the same work as ours a second time, and
- names a registry row (Template_<name> or Template_<name>_Delete), or one of the templates
  listed in NON_REGISTRY_TEMPLATES.

Scoped to Core. Giving's rows join when Giving's templates, or its reasons, are written.

Packaged before-save flows (before-save flows), in every package: a flow that is
not a template is a packaged automation, and

- is named after a registry row with no Handler_Class__c (its switch), and every such row has
  its flow, so the dispatcher and the flow never both own one rule;
- ships Active;
- unless its row always runs, reads the Automation Control setting (Pause All, Bypass and
  the timed pause), its own switch row, and, for a module's row, the Module Manager list.

A Core row whose packaged flow ships needs no template: the flow itself can be saved as a
copy.
"""

import glob
import os
import sys
import xml.etree.ElementTree as ET

NS = "http://soap.sforce.com/2006/04/metadata"
# Core and the packages whose registry rows this check reads, including the Rollup Builder.
PACKAGES = ("core", "rollups", "nonprofit", "events")
# Areas of those packages whose templates are not built yet: their rows are left out (the
# Fundraising rollup rows name no module and start Giving_).
UNCHECKED_MODULES = {"Giving", "Scholarships"}
UNCHECKED_PREFIX = "Giving_"
REGISTRY_GLOBS = [
    f"packages/{package}/main/default/customMetadata/Automation_Registry.*.md-meta.xml"
    for package in PACKAGES
]
FLOW_DIRS = [f"packages/{package}/main/default/flows" for package in PACKAGES]
GUIDE = "docs/admin-guide/flow-templates.md"

# Templates that copy no registry row. The rollup template for an administrator's own object
# arrives with the rollup rework (slice S10) and is named here so this check accepts it.
NON_REGISTRY_TEMPLATES = {"Recalculate_Rollups", "Before_Save_Field_Rule"}

ALL_REGISTRY_GLOB = "packages/*/main/default/customMetadata/Automation_Registry.*.md-meta.xml"
ALL_FLOW_GLOB = "packages/*/main/default/flows/*.flow-meta.xml"
CONTROL_READS = (
    "$Setup.BarnCRM_Automation_Control__c.Pause_All__c",
    "$Setup.BarnCRM_Automation_Control__c.Bypass__c",
    "$Setup.BarnCRM_Automation_Control__c.Paused_Until__c",
    "<object>Automation_Setting__c</object>",
)


def q(tag):
    return f"{{{NS}}}{tag}"


def registry_rows():
    """(DeveloperName, label, always_runs) for every Core registry record."""
    rows = []
    for path in sorted(path for pattern in REGISTRY_GLOBS for path in glob.glob(pattern)):
        name = os.path.basename(path)[len("Automation_Registry.") : -len(".md-meta.xml")]
        root = ET.parse(path).getroot()
        label = (root.findtext(q("label")) or "").strip()
        always = False
        module = ""
        for values in root.findall(q("values")):
            field = (values.findtext(q("field")) or "").strip()
            if field == "Always_Runs__c":
                always = (values.findtext(q("value")) or "").strip().lower() == "true"
            elif field == "Module__c":
                module = (values.findtext(q("value")) or "").strip()
        if module in UNCHECKED_MODULES or (not module and name.startswith(UNCHECKED_PREFIX)):
            continue
        rows.append((name, label, always))
    return rows


def flow_rows():
    """{DeveloperName: (always_runs, module)} for every registry row, in any package, that
    names no handler class: the switch of a packaged flow."""
    rows = {}
    for path in sorted(glob.glob(ALL_REGISTRY_GLOB)):
        name = os.path.basename(path)[len("Automation_Registry.") : -len(".md-meta.xml")]
        values = {}
        for entry in ET.parse(path).getroot().findall(q("values")):
            values[(entry.findtext(q("field")) or "").strip()] = (
                entry.findtext(q("value")) or ""
            ).strip()
        if not values.get("Handler_Class__c"):
            rows[name] = (values.get("Always_Runs__c", "").lower() == "true", values.get("Module__c", ""))
    return rows


def packaged_flow_problems():
    """Problems with packaged (non-template) flows, and the names of those flows."""
    problems = []
    rows = flow_rows()
    flows = {}
    for path in sorted(glob.glob(ALL_FLOW_GLOB)):
        root = ET.parse(path).getroot()
        if (root.findtext(q("isTemplate")) or "").strip() == "true":
            continue
        flows[os.path.basename(path)[: -len(".flow-meta.xml")]] = path
    for flow, path in flows.items():
        root = ET.parse(path).getroot()
        if flow not in rows:
            problems.append(
                f"{flow}: a packaged flow is named after a registry row with no Handler_Class__c."
            )
            continue
        if (root.findtext(q("status")) or "").strip() != "Active":
            problems.append(f"{flow}: a packaged flow ships Active; its switch is its registry row.")
        always, module = rows[flow]
        if always:
            continue
        with open(path, encoding="utf-8") as handle:
            text = handle.read()
        needed = list(CONTROL_READS) + [f"<stringValue>{flow}</stringValue>"]
        if module and module.lower() != "core":
            needed += ["<object>Setting_Value__mdt</object>", f"<stringValue>{module}</stringValue>"]
        for token in needed:
            if token not in text:
                problems.append(f"{flow}: does not read {token} (copy Grant_Requirement_Dates).")
    for name in rows:
        if name not in flows:
            problems.append(f"{name}: registry row names no Handler_Class__c and ships no flow {name}.")
    return problems, set(flows)


def guide_without_template():
    """Labels the admin guide lists as having no template."""
    labels = set()
    if not os.path.exists(GUIDE):
        return labels
    with open(GUIDE, encoding="utf-8") as handle:
        for line in handle:
            cells = [cell.strip() for cell in line.strip().strip("|").split("|")]
            if len(cells) >= 2 and cells[1].startswith("None"):
                labels.add(cells[0])
    return labels


def main():
    problems = []
    rows = registry_rows()
    names = {name for name, _, _ in rows}
    templates = {}
    flow_paths = [
        path
        for flow_dir in FLOW_DIRS
        for path in glob.glob(os.path.join(flow_dir, "Template_*.flow-meta.xml"))
    ]
    for path in sorted(flow_paths):
        templates[os.path.basename(path)[: -len(".flow-meta.xml")]] = path

    for flow, path in templates.items():
        root = ET.parse(path).getroot()
        if (root.findtext(q("isTemplate")) or "").strip() != "true":
            problems.append(f"{flow}: isTemplate must be true.")
        status = (root.findtext(q("status")) or "").strip()
        if status != "Draft":
            problems.append(f"{flow}: status is '{status}'; a template ships as Draft.")
        base = flow[len("Template_") :]
        if base.endswith("_Delete"):
            base = base[: -len("_Delete")]
        if base not in names and base not in NON_REGISTRY_TEMPLATES:
            problems.append(f"{flow}: names no Core Automation Registry row.")

    flow_problems, packaged_flows = packaged_flow_problems()
    problems.extend(flow_problems)

    reasons = guide_without_template()
    checked = 0
    for name, label, always in rows:
        if always:
            continue
        checked += 1
        if f"Template_{name}" in templates or name in packaged_flows:
            continue
        if label in reasons:
            continue
        problems.append(
            f"{name} ({label}): no flow Template_{name} and no 'None' row for it in {GUIDE}. "
            "Ship the template, or say in the guide why there is none."
        )

    for problem in problems:
        print(problem)
    if problems:
        print(f"check-flow-templates.py: FAILED, {len(problems)} problem(s) above")
        return 1
    print(
        f"check-flow-templates.py: OK, {checked} switchable Core automations each have a "
        f"template or a reason, {len(templates)} templates ship inactive, "
        f"{len(packaged_flows)} packaged flows each read their switches"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())

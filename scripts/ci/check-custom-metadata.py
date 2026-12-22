#!/usr/bin/env python3
"""Checks every shipped custom metadata record against its type definition.

A record that names a field the type does not define deploys nowhere: the
metadata API refuses the whole deployment. The offline Apex compiler does not
see custom metadata records, so nothing else in the check suite catches it.
This ran because three Automation Registry records reached main naming
Default_Enabled__c, a field that belongs to Naming Pattern, not to that type.

It also checks a Setting Definition row against the org it would be installed
into: when it saves to a custom object, the field its Setting_Key__c names has to
be defined on that object. A row naming a field that is not there deploys cleanly
and then tells the administrator "That setting does not exist in this org" the
first time anybody saves that panel. And it checks each row's place in the
Settings console (section, group, box, section icon and order) for agreement,
since Core reads those as data and lists nothing by name.

It also checks the other half of a Setting Definition row whose Data_Type__c is
Component: the settings console can only render a component it names in its own
switch of static imports (a dynamic import is not namespaced in a managed install). A row
naming a component the console does not import deploys cleanly and then shows
"not installed" to the administrator, which is a defect only a person opening
that page in an org would ever see.

It also checks the shape of every record, because the metadata API reports these
badly or not at all. A record that writes xsi:type="xsd:string" without declaring
the xsd prefix fails the whole deployment with UNKNOWN_EXCEPTION and no component
error, which is what kept every org run red at the custom metadata stage until
2026-09-22. A label longer than 40 characters, or one given as an attribute
instead of a <label> element, fails only in an org.

It also checks every shipped migration import template (Template_Key__c starting
npc_ or npsp_) against its sample export in docs/admin-guide/samples/, named
after the key (npc_gift_transactions reads npc-gift-transactions.csv). The Apex
tests build their rows from the template's own headings, so a heading misspelt
in the template would pass them and then match no column of a real export. The
sample is written the way the export heads its columns: every sample heading has
to be one of the template's source headings, and every template heading has to
be in the sample, except the Fund 2 to Fund 5 and Amount 2 to Amount 5 columns
an administrator adds by hand for a split gift. Headings compare ignoring
capitals, as the importer compares them.
"""

import csv
import glob
import json
import os
import re
import sys
from html import unescape

LABEL = re.compile(r"<label>([^<]*)</label>")
LABEL_LIMIT = 40
FIELD = re.compile(r"<field>([^<]+)</field>")
VALUE_FOR = (
    lambda field: re.compile(
        r"<field>" + field + r"</field>\s*<value[^>]*>([^<]*)</value>", re.DOTALL
    )
)
CONSOLE = "packages/core/main/default/lwc/settingsConsole/settingsConsole.js"
SETUP_VALUE_SELECTOR = "packages/core/main/default/classes/SetupValueSelector.cls"
CONSOLE_CASE = re.compile(r"case '([A-Za-z0-9_]+)':")
NAVIGATION_GROUPS = (
    "Organization",
    "People",
    "Data",
    "Fundraising",
    "Programs",
    "Activities",
    "System",
)
# The boxes shown last and closed until opened: read from CLOSED_BOXES in settingsGroups.js, so
# the list is written in one place.
SETTINGS_GROUPS = "packages/core/main/default/lwc/settingsConsole/settingsGroups.js"
# The console modules that keep rows by id (rowId, the DeveloperName): none may look a row up by
# its settings field, which two modules may share (Reminders_Enabled__c), so that rows of
# different modules never collide in edits, hiding, search or saving.
ROW_ID_FILES = (
    "packages/core/main/default/lwc/settingsConsole/settingsConsole.js",
    "packages/core/main/default/lwc/settingsConsole/settingsShownWhen.js",
    "packages/core/main/default/lwc/settingsConsole/settingsGroups.js",
    "packages/core/main/default/lwc/settingsSearch/settingsSearch.js",
)
# A DOM node's data-key (dataset.key) holds the row id already, so it is not a settings field.
KEY_AS_ID = re.compile(
    r"\[\s*\w+(?<!dataset)\.key\s*\]"
    r"|\.(?:add|has|delete|get|set)\(\s*\w+\.key\b"
    r"|(?<!dataset)\.key\s*===?"
    r"|===?\s*\w+(?<!dataset)\.key\b"
)


def closed_boxes(path=SETTINGS_GROUPS):
    """The CLOSED_BOXES list of settingsGroups.js, its string constants resolved."""
    source = open(path, encoding="utf-8").read()
    constants = dict(re.findall(r"export const (\w+) = '([^']*)';", source))
    found = re.search(r"export const CLOSED_BOXES = \[([^\]]*)\]", source)
    if not found:
        raise SystemExit(f"{path}: has no CLOSED_BOXES list for check-custom-metadata.py to read")
    boxes = set()
    for item in (part.strip() for part in found.group(1).split(",")):
        if not item:
            continue
        if len(item) > 1 and item[0] == item[-1] == "'":
            boxes.add(item[1:-1])
        elif item in constants:
            boxes.add(constants[item])
        else:
            raise SystemExit(f"{path}: CLOSED_BOXES names {item}, which is not a string constant")
    return boxes


CLOSED_BOXES = closed_boxes()
SETTING_DEFINITIONS = "packages/*/main/default/customMetadata/Setting_Definition.*.md-meta.xml"
CORE_SETTINGS_OBJECT = "BarnCRM_Settings__c"
IMPORT_TEMPLATES = "packages/*/main/default/customMetadata/Import_Template_Default.*.md-meta.xml"
MIGRATION_KEY = re.compile(r"^(npc|npsp)_")
SAMPLES = "docs/admin-guide/samples"
ADDED_BY_HAND = re.compile(r"^(fund|amount) [2-5]$")


def type_definitions():
    """Every custom metadata type in the repo, by name without the __mdt suffix."""
    return {
        os.path.basename(path)[: -len("__mdt")]: path
        for path in glob.glob("packages/*/main/default/objects/*__mdt")
    }


def defined_fields(type_path):
    return {
        os.path.basename(path)[: -len(".field-meta.xml")]
        for path in glob.glob(f"{type_path}/fields/*.field-meta.xml")
    }


def value_of(text, field):
    """The value of one field in a custom metadata record, or None."""
    found = VALUE_FOR(field).search(text)
    return found.group(1).strip() if found else None


def console_components():
    """Every component name the settings console can actually import."""
    return set(CONSOLE_CASE.findall(open(CONSOLE, encoding="utf-8").read()))


def check_console_components(problems):
    """Every Component setting row names a component the console imports.

    Every package, not only Core. This scanned Core's directory alone until a Giving row named
    `receiptSettings`, a Giving component, and the Receipts panel rendered as not installed for
    every administrator while the check passed. The rows most likely to get this wrong are
    exactly the ones this used to skip, because a module author is the person who has a
    component Core cannot import.
    """
    importable = console_components()
    for record in sorted(
        glob.glob("packages/*/main/default/customMetadata/Setting_Definition.*.md-meta.xml")
    ):
        text = open(record, encoding="utf-8").read()
        if value_of(text, "Data_Type__c") != "Component":
            continue
        component = value_of(text, "Component__c")
        if not component:
            # A Component row with no component navigates away instead.
            continue
        if component not in importable:
            problems.append(
                f"{record}: names the component {component}, which settingsConsole.js "
                "does not import, so the settings console would show it as not installed"
            )


def settings_objects():
    """Every custom object in the repo, with the fields it defines, by name."""
    objects = {}
    for path in glob.glob("packages/*/main/default/objects/*"):
        objects[os.path.basename(path)] = defined_fields(path)
    return objects


def check_placement(problems):
    """Every shown Setting Definition row says where it sits, and a section's rows agree.

    A row's place is data: Section__c (the page), Group__c (the navigation group, blank for
    More), Box__c (the box on the page), and, on one row per section, Section_Icon__c and
    Section_Order__c. Core reads them as they are, so the checks are here:
    - rows of one section that set Group__c, Section_Icon__c or Section_Order__c agree;
    - Group__c is one of the navigation groups;
    - a section placed in a group gives its icon and its order on at least one row;
    - on a page where any row names a box other than a closed box (CLOSED_BOXES), every row
      names one, since a row that names none lands in a stray box titled with the page.
    Hidden rows are never shown and are left out.
    """
    by_section = {}
    for record in sorted(glob.glob(SETTING_DEFINITIONS)):
        text = open(record, encoding="utf-8").read()
        if value_of(text, "Data_Type__c") == "Hidden":
            continue
        section = value_of(text, "Section__c")
        if not section:
            problems.append(f"{record}: is shown but names no Section__c")
            continue
        by_section.setdefault(section, []).append((record, text))
    for section, rows in sorted(by_section.items()):
        for field in ("Group__c", "Section_Icon__c", "Section_Order__c"):
            values = {value_of(text, field) for _, text in rows} - {None, ""}
            if len(values) > 1:
                problems.append(
                    f"section {section}: its rows give different {field} values "
                    f"({', '.join(sorted(values))}); give one, or the same on every row"
                )
        groups = {value_of(text, "Group__c") for _, text in rows} - {None, ""}
        for record, text in rows:
            group = value_of(text, "Group__c")
            if group and group not in NAVIGATION_GROUPS:
                problems.append(
                    f"{record}: Group__c {group} is not one of {', '.join(NAVIGATION_GROUPS)}"
                )
        if groups:
            for field in ("Section_Icon__c", "Section_Order__c"):
                if not any(value_of(text, field) for _, text in rows):
                    problems.append(
                        f"section {section}: no row gives {field}, so the section has no "
                        "icon or place of its own in its group"
                    )
        boxes = {value_of(text, "Box__c") for _, text in rows} - {None, ""}
        if boxes - CLOSED_BOXES:
            for record, text in rows:
                if not value_of(text, "Box__c"):
                    problems.append(
                        f"{record}: names no Box__c on the page {section}, where other rows "
                        "do, so it would show in a stray box titled with the page"
                    )


def check_setting_rows(problems):
    """Every Setting Definition row that saves to an object names a field that object defines.

    This ran because a settings panel can only refuse what it cannot find: `SettingsService`
    throws "That setting does not exist in this org" for a key its settings object does not
    define, and nothing before this point compares the two. A Settings_Object__c that no
    package defines as an object is a settings group, held as custom metadata by name, and
    check-setting-defaults.py checks those rows instead.
    """
    objects = settings_objects()
    setup_values = set(re.findall(r"KEY_\w+ = '(\w+)'", open(SETUP_VALUE_SELECTOR).read()))
    for record in sorted(glob.glob(SETTING_DEFINITIONS)):
        text = open(record, encoding="utf-8").read()
        if value_of(text, "Data_Type__c") == "Component":
            continue
        if value_of(text, "Data_Type__c") == "Hidden" and not value_of(text, "Setting_Key__c"):
            # A value only BarnCRM writes, held by name in Setting Value (settings as
            # custom metadata), with no key behind it.
            continue
        if value_of(text, "Data_Type__c") == "SetupValue":
            # A value Setup holds, shown read only. The console shows only the keys
            # SetupValueSelector lists and silently leaves any other row out, so check it here.
            key = value_of(text, "Setting_Key__c")
            if value_of(text, "Settings_Object__c") != "Organization" or key not in setup_values:
                problems.append(
                    f"{record}: is a SetupValue row naming Organization.{key}, which "
                    "SetupValueSelector does not show, so the console would leave it out"
                )
            continue
        if value_of(text, "Data_Type__c") == "Number" and not (
            value_of(text, "Min_Value__c") and value_of(text, "Max_Value__c")
        ):
            # A number with no range is saved as typed and then clamped by whatever
            # reads it, so the console shows a value that is not in effect.
            problems.append(
                f"{record}: is a Number row without both Min_Value__c and Max_Value__c, so "
                "the console would accept a value BarnCRM does not use"
            )
        key = value_of(text, "Setting_Key__c")
        if not key:
            problems.append(f"{record}: is not a Component row and names no Setting_Key__c")
            continue
        settings_object = value_of(text, "Settings_Object__c") or CORE_SETTINGS_OBJECT
        fields = objects.get(settings_object)
        if settings_object == CORE_SETTINGS_OBJECT or fields is None:
            # Core's group and each module's: a name, not an object, read and saved from the
            # row alone (settings as custom metadata).
            continue
        if key not in fields:
            problems.append(
                f"{record}: names the setting {key}, which {settings_object} does not define, "
                "so saving that panel would tell the administrator the setting does not exist"
            )


def check_shown_when(problems):
    """Every Shown_When__c condition names a shipped row and a value that row can hold.

    The console ignores a condition naming a row that is not installed, so a misspelt name
    would leave the row showing for good; this catches it in the repo, where every row ships.
    A Checkbox holds true or false; a Picklist holds one of its Picklist_Values__c values.
    """
    rows = {}
    for record in sorted(glob.glob(SETTING_DEFINITIONS)):
        name = os.path.basename(record)[len("Setting_Definition."):-len(".md-meta.xml")]
        rows[name] = (record, open(record, encoding="utf-8").read())
    for name, (record, text) in sorted(rows.items()):
        shown_when = value_of(text, "Shown_When__c")
        if not shown_when:
            continue
        for condition in shown_when.split("|"):
            controller, _, wanted = (part.strip() for part in condition.partition("="))
            if controller not in rows:
                problems.append(f"{record}: Shown_When__c names {controller}, which no row ships")
                continue
            if controller == name:
                problems.append(f"{record}: Shown_When__c names the row itself")
                continue
            target = rows[controller][1]
            data_type = value_of(target, "Data_Type__c")
            if data_type == "Checkbox" and wanted not in ("true", "false"):
                problems.append(f"{record}: {controller} is a checkbox; use true or false, not {wanted}")
            elif data_type == "Picklist":
                choices = [
                    choice.split(":", 1)[0].strip()
                    for choice in (value_of(target, "Picklist_Values__c") or "").split(";")
                ]
                if wanted not in choices:
                    problems.append(
                        f"{record}: {wanted} is not one of {controller}'s values ({', '.join(choices)})"
                    )
    problems.extend(shown_when_loops(rows))


def shown_when_loops(rows):
    """Rows whose Shown When chain comes back to a row already in it (A shown when B, B when A).

    The console shows such rows rather than hide them for good, but which ones show would then
    depend on the rows' order, so a loop is refused here. `rows` is DeveloperName to
    (record path, text); one problem per loop, named by its rows in order.
    """
    controllers = {}
    for name, (_, text) in rows.items():
        shown_when = value_of(text, "Shown_When__c") or ""
        controllers[name] = [
            part.partition("=")[0].strip()
            for part in shown_when.split("|")
            if part.partition("=")[0].strip() in rows
        ]
    problems = []
    seen_loops = set()
    for start in sorted(rows):
        path = [start]
        stack = [(start, iter(controllers[start]))]
        while stack:
            name, following = stack[-1]
            target = next(following, None)
            if target is None:
                stack.pop()
                path.pop()
                continue
            if target in path:
                loop = path[path.index(target):]
                key = frozenset(loop)
                if key not in seen_loops and len(loop) > 1:
                    seen_loops.add(key)
                    problems.append(
                        f"{rows[loop[0]][0]}: Shown_When__c makes a loop "
                        f"({' -> '.join(loop + [target])}); a row cannot wait on itself"
                    )
                continue
            path.append(target)
            stack.append((target, iter(controllers[target])))
    return problems


def check_row_ids(problems):
    """The console knows each row by its DeveloperName and saves it by that name.

    A save may also name a row by its settings field (a panel does), so no DeveloperName may
    read like another row's Setting_Key__c, and the console modules never look a row up by its
    field (KEY_AS_ID in ROW_ID_FILES): two modules may each have a Reminders_Enabled__c, and a
    lookup by field once hid one module's switch with another's and saved it to the wrong one.
    """
    names = {}
    keys = {}
    for record in sorted(glob.glob(SETTING_DEFINITIONS)):
        name = os.path.basename(record)[len("Setting_Definition."):-len(".md-meta.xml")]
        names[name.lower()] = record
        key = value_of(open(record, encoding="utf-8").read(), "Setting_Key__c")
        if key:
            keys.setdefault(key.lower(), []).append(record)
    for name in sorted(set(names) & set(keys)):
        # A panel row may give its own name as its key: that reaches only itself.
        for other in keys[name]:
            if other != names[name]:
                problems.append(
                    f"{names[name]}: its DeveloperName is also the Setting_Key__c of {other}, so a "
                    "save naming it could reach either row"
                )
    for path in ROW_ID_FILES:
        for number, line in enumerate(open(path, encoding="utf-8"), 1):
            if KEY_AS_ID.search(line):
                problems.append(
                    f"{path}:{number}: looks a row up by its settings field (.key); use rowId(row), "
                    "the DeveloperName, since two modules may share a field name"
                )


def check_migration_samples(problems):
    """Each migration template's headings against the sample export the admin guide ships."""
    for record in sorted(glob.glob(IMPORT_TEMPLATES)):
        text = open(record, encoding="utf-8").read()
        key = value_of(text, "Template_Key__c")
        if not key or not MIGRATION_KEY.match(key):
            continue
        sample = os.path.join(SAMPLES, key.replace("_", "-") + ".csv")
        if not os.path.exists(sample):
            problems.append(f"{record}: migration template {key} has no sample export {sample}")
            continue
        try:
            mapping = json.loads(unescape(value_of(text, "Column_Mapping_JSON__c") or ""))
            sources = {column["source"].strip().lower() for column in mapping["columns"]}
        except (ValueError, KeyError, TypeError):
            problems.append(f"{record}: Column_Mapping_JSON__c cannot be read")
            continue
        with open(sample, encoding="utf-8", newline="") as handle:
            header = {heading.strip().lower() for heading in next(csv.reader(handle), [])}
        for heading in sorted(header - sources):
            problems.append(f"{sample}: heading {heading!r} is not a column {key} reads")
        for heading in sorted(sources - header):
            if not ADDED_BY_HAND.match(heading):
                problems.append(f"{record}: heading {heading!r} is not in the sample export {sample}")


def main():
    types = type_definitions()
    problems = []
    checked = 0

    for record in sorted(glob.glob("packages/*/main/default/customMetadata/*.md-meta.xml")):
        type_name = os.path.basename(record).split(".")[0]
        type_path = types.get(type_name)
        if type_path is None:
            problems.append(f"{record}: no {type_name}__mdt definition in any package")
            continue
        fields = defined_fields(type_path)
        checked += 1
        text = open(record, encoding="utf-8").read()
        if "xsd:" in text and 'xmlns:xsd="http://www.w3.org/2001/XMLSchema"' not in text:
            problems.append(f"{record}: uses the xsd: prefix without declaring xmlns:xsd on the root element")
        label = LABEL.search(text)
        if label is None:
            problems.append(f"{record}: has no <label> element")
        elif not label.group(1).strip():
            problems.append(f"{record}: has an empty label")
        elif len(label.group(1)) > LABEL_LIMIT:
            problems.append(
                f"{record}: label is {len(label.group(1))} characters, over the platform limit of {LABEL_LIMIT}"
            )
        for named in FIELD.findall(text):
            if named not in fields:
                problems.append(f"{record}: names {named}, which {type_name}__mdt does not define")

    check_console_components(problems)
    check_setting_rows(problems)
    check_placement(problems)
    check_shown_when(problems)
    check_row_ids(problems)
    check_migration_samples(problems)

    for problem in problems:
        print(problem, file=sys.stderr)
    if problems:
        print(f"check-custom-metadata.py: FAILED, {len(problems)} problem(s) above", file=sys.stderr)
        return 1
    print(f"check-custom-metadata.py: OK, {checked} records match their type")
    return 0


if __name__ == "__main__":
    sys.exit(main())

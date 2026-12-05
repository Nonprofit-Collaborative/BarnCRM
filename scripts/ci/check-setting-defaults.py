#!/usr/bin/env python3
"""Checks that every setting reads its shipped default on an org that has never saved it.

Every BarnCRM setting, Core's and each module's, lives in the settings store: an unsaved setting is its Setting Definition's
`Default_Value__c` and nothing else. So a default that is missing, or is not a JSON literal,
reads as nothing on every fresh install, raises nothing, and logs nothing.

That is not hypothetical. The relationship reciprocal upkeep behind
`Relationship_Auto_Reciprocal__c`, whose admin guide said it ships on, read false on an org
that had never saved it, and an org run showed thirteen failures, every count exactly half
of what was expected.

The gate:
- Every Setting Definition's `Default_Value__c`, when present, is one JSON literal.
- A registered module's Checkbox, Number and Picklist rows ship a default.
- DeveloperNames, and group plus key, are unique across packages (the store names a value by
  the DeveloperName, and every package shares one namespace), and each Setting Module record
  names its own group and prefix.
- A module's Picklist_Values__c fits the short read.
- No hierarchy custom setting ships a checkbox switched on: a hierarchy setting read through
  `getOrgDefaults()` on an org that has never saved it comes back with every checkbox false,
  so a ship-on checkbox belongs in a Setting Definition. No class outside the tests saves the
  record `getOrgDefaults()` returned, which would write those falses back.
"""

import glob
import html
import json
import os
import re
import sys
import xml.etree.ElementTree as ET

NS = "http://soap.sforce.com/2006/04/metadata"
CORE_SETTINGS = "BarnCRM_Settings__c"
APEX_CLASSES = "packages/*/main/default/classes/*.cls"
DEFINITIONS = "packages/*/main/default/customMetadata/Setting_Definition.*.md-meta.xml"
REGISTRY = "packages/*/main/default/customMetadata/Setting_Module.*.md-meta.xml"
# Row types that always have a value to read, so a registered module ships it as the default.
DEFAULT_REQUIRED = {"Checkbox", "Number", "Picklist"}
PREFIX_SHAPE = re.compile(r"^[A-Za-z][A-Za-z0-9_]*$")
# ModuleSettings reads a module's rows through SettingDefinitionSelector.getAllShortFields(),
# which cuts every long text area to 255 characters, so a longer Picklist_Values__c loses its
# last choices without a word. Core's rows are read in full.
SHORT_FIELD_LIMIT = 255


def q(tag):
    return f"{{{NS}}}{tag}"


def text_of(element, tag):
    child = element.find(q(tag))
    return (child.text or "").strip() if child is not None and child.text else ""


def definition_value(text, field):
    found = re.search(
        r"<field>" + field + r"</field>\s*<value[^>]*?(?:/>|>(.*?)</value>)", text, re.DOTALL
    )
    return found.group(1).strip() if found and found.group(1) else ""


def json_literal(text):
    """True when the text is one JSON literal (true, 7, "Both"), as the store parses it."""
    try:
        json.loads(text)
        return True
    except ValueError:
        return False


def hierarchy_setting_objects():
    """Every hierarchy custom setting object in the repository, as (object name, fields dir)."""
    found = []
    for path in sorted(glob.glob("packages/*/main/default/objects/*/*.object-meta.xml")):
        root = ET.parse(path).getroot()
        if text_of(root, "customSettingsType") != "Hierarchy":
            continue
        directory = os.path.dirname(path)
        found.append((os.path.basename(directory), os.path.join(directory, "fields")))
    return found


def ship_on_checkboxes(object_name, fields_dir):
    """Problems for each checkbox of a hierarchy setting that declares a default of true."""
    problems = []
    for path in sorted(glob.glob(os.path.join(fields_dir, "*.field-meta.xml"))):
        root = ET.parse(path).getroot()
        if text_of(root, "type") == "Checkbox" and text_of(root, "defaultValue").lower() == "true":
            problems.append(
                f"{object_name}.{text_of(root, 'fullName')} declares defaultValue true, but Apex "
                f"reads false until the org saves the record. Make it a Setting Definition with "
                f"Default_Value__c true instead."
            )
    return problems


def registry_problems():
    """Setting Module records: each names a settings group other than Core's and a prefix, and
    neither repeats. Returns the registered groups and the problems."""
    problems = []
    groups = {}
    prefixes = {}
    for path in sorted(glob.glob(REGISTRY)):
        text = open(path, encoding="utf-8").read()
        group = definition_value(text, "Settings_Object__c")
        prefix = definition_value(text, "Key_Prefix__c")
        if not group or not prefix:
            problems.append(f"{path}: a Setting Module names both Settings_Object__c and Key_Prefix__c.")
            continue
        if group == CORE_SETTINGS:
            problems.append(f"{path}: Core's settings are not a module's; register the module's own group.")
        if not PREFIX_SHAPE.match(prefix):
            problems.append(f"{path}: Key_Prefix__c {prefix!r} must be letters, digits and underscores.")
        if group.lower() in groups:
            problems.append(f"{path}: {group} is already registered by {groups[group.lower()]}.")
        if prefix.lower() in prefixes:
            problems.append(f"{path}: the prefix {prefix} is already used by {prefixes[prefix.lower()]}.")
        groups[group.lower()] = path
        prefixes[prefix.lower()] = path
    return set(groups), problems


def picklist_length_problems(path, group, values):
    """A module (non-Core) row's Picklist_Values__c, unescaped, fits in SHORT_FIELD_LIMIT."""
    if group == CORE_SETTINGS or not values:
        return []
    length = len(html.unescape(values))
    if length <= SHORT_FIELD_LIMIT:
        return []
    return [
        f"{path}: Picklist_Values__c is {length} characters; a module's rows are read cut to "
        f"{SHORT_FIELD_LIMIT} (SettingDefinitionSelector.getAllShortFields), so its last "
        f"choices would be lost. Shorten the labels."
    ]


def store_definition_problems(registered_groups):
    """Unique names and keys across packages; every default a JSON literal; a registered
    module's Checkbox, Number and Picklist rows ship one. Returns (problems, rows checked)."""
    problems = []
    names = {}
    keys = {}
    checked = 0
    for path in sorted(glob.glob(DEFINITIONS)):
        checked += 1
        text = open(path, encoding="utf-8").read()
        name = os.path.basename(path)[len("Setting_Definition.") : -len(".md-meta.xml")]
        if name.lower() in names:
            problems.append(f"{path}: the key {name} is also shipped by {names[name.lower()]}.")
        names[name.lower()] = path
        group = definition_value(text, "Settings_Object__c") or CORE_SETTINGS
        key = definition_value(text, "Setting_Key__c")
        if key:
            pair = (group.lower(), key.lower())
            if pair in keys:
                problems.append(f"{path}: {group}.{key} is also edited by {keys[pair]}.")
            keys[pair] = path
        problems.extend(picklist_length_problems(path, group, definition_value(text, "Picklist_Values__c")))
        default = definition_value(text, "Default_Value__c")
        if default and not json_literal(default):
            problems.append(f"{path}: Default_Value__c {default} is not a JSON literal, so it reads as no default.")
        kind = definition_value(text, "Data_Type__c")
        if group.lower() in registered_groups and kind in DEFAULT_REQUIRED and not default:
            problems.append(
                f"{path}: a {kind} row of a module in the store ships no Default_Value__c, so an "
                f"org that never saved it reads nothing. Ship the default as a JSON literal."
            )
    return problems, checked


def is_test_class(path, source):
    return path.endswith("Test.cls") or re.search(r"^\s*@IsTest\b", source, re.I | re.M)


def raw_settings_saves(settings_objects):
    """Classes that save a settings record taken from getOrgDefaults(), outside the tests."""
    names = "|".join(re.escape(name) for name in settings_objects)
    if not names:
        return []
    taken = re.compile(r"(\w+)\s*=\s*(?:" + names + r")\.getOrgDefaults\(\)")
    problems = []
    for path in sorted(glob.glob(APEX_CLASSES)):
        with open(path, encoding="utf-8") as handle:
            source = handle.read()
        if is_test_class(path, source):
            continue
        variables = set(taken.findall(source))
        # A record wrapped in a list before the DML is the same save.
        for variable in list(variables):
            wrapped = r"(\w+)\s*=\s*new\s+List<\w+>\s*\{\s*" + variable + r"\s*\}"
            variables.update(re.findall(wrapped, source))
        for variable in sorted(variables):
            dml = (
                r"(Database\.(?:insert|update|upsert)\(\s*" + variable + r"\b"
                r"|\b(?:insert|update|upsert)\s+" + variable + r"\s*;)"
            )
            if re.search(dml, source, re.I):
                problems.append(
                    f"{path} saves `{variable}`, a settings record taken from getOrgDefaults(). "
                    f"On an org that has never saved, its checkboxes are false, so this save "
                    f"writes those falses back. Save a new record with only the fields it sets."
                )
    return problems


def main():
    registered_groups, problems = registry_problems()
    definition_problems, checked = store_definition_problems(registered_groups)
    problems.extend(definition_problems)
    settings_objects = []
    for object_name, fields_dir in hierarchy_setting_objects():
        settings_objects.append(object_name)
        problems.extend(ship_on_checkboxes(object_name, fields_dir))
    problems.extend(raw_settings_saves(settings_objects))

    if problems:
        print("Settings whose shipped default would read wrong:")
        for problem in problems:
            print(f"  - {problem}")
        print("")
        print("Background: an unsaved setting reads only its shipped default.")
        return 1

    print(
        f"Checked {checked} Setting Definitions and {len(settings_objects)} hierarchy settings: "
        f"every default reads as shipped; no raw settings saves."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())

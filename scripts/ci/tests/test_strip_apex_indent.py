"""strip-apex-indent.py: leading whitespace goes, everything else stays."""

import importlib.util
import json
import os
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "scripts", "ci"))

spec = importlib.util.spec_from_file_location(
    "strip_apex_indent", os.path.join(REPO, "scripts", "packaging", "strip-apex-indent.py")
)
strip = importlib.util.module_from_spec(spec)
spec.loader.exec_module(strip)
from apex_source import without_comments  # noqa: E402

FIXTURE = (
    "public with sharing class Sample {\n"
    "\t/**\n"
    "\t * A block comment.\n"
    "\t   Indented continuation with 'a quote.\n"
    "\t */\n"
    "\tpublic static String greet(String name) {\n"
    "\t\tString a = '  two leading spaces after the quote';\n"
    "\t\tString b = 'it\\'s \\\\' + '\ttab after quote';\n"
    "\t\t// a comment with 'an apostrophe\n"
    "\t\treturn a + b;   \n"
    "\t}\n"
    "\n"
    "   \t \n"
    "}\n"
)


class StripIndentTest(unittest.TestCase):
    def test_removes_leading_tabs_and_spaces_only(self):
        self.assertEqual(
            strip.strip_indent(FIXTURE),
            "public with sharing class Sample {\n"
            "/**\n"
            "* A block comment.\n"
            "Indented continuation with 'a quote.\n"
            "*/\n"
            "public static String greet(String name) {\n"
            "String a = '  two leading spaces after the quote';\n"
            "String b = 'it\\'s \\\\' + '\ttab after quote';\n"
            "// a comment with 'an apostrophe\n"
            "return a + b;   \n"
            "}\n"
            "\n"
            "\n"
            "}\n",
        )

    def test_line_numbers_are_unchanged(self):
        out = strip.strip_indent(FIXTURE)
        self.assertEqual(out.count("\n"), FIXTURE.count("\n"))
        for before, after in zip(FIXTURE.split("\n"), out.split("\n")):
            self.assertEqual(before.lstrip(" \t"), after)

    def test_quote_in_comment_does_not_open_a_string(self):
        text = "  // it's\n    x = 1;\n  /* don't */\n    y = 2;\n"
        self.assertEqual(strip.strip_indent(text), "// it's\nx = 1;\n/* don't */\ny = 2;\n")

    def test_line_starting_inside_a_string_is_left_alone(self):
        text = "x = 'abc\\\n    def';\n    y = 1;\n"
        self.assertEqual(strip.strip_indent(text), "x = 'abc\\\n    def';\ny = 1;\n")

    def test_is_idempotent_and_keeps_crlf(self):
        once = strip.strip_indent(FIXTURE.replace("\n", "\r\n"))
        self.assertEqual(strip.strip_indent(once), once)
        self.assertEqual(once.count("\r\n"), FIXTURE.count("\n"))

    def test_counted_size_drops_by_the_indentation_of_code(self):
        before = without_comments(FIXTURE)
        saved = len(before) - len(without_comments(strip.strip_indent(FIXTURE)))
        indent = sum(len(line) - len(line.lstrip(" \t")) for line in before.split("\n"))
        self.assertGreater(saved, 0)
        self.assertEqual(saved, indent)


class StageTest(unittest.TestCase):
    def test_stage_strips_apex_and_copies_everything_else_byte_for_byte(self):
        with tempfile.TemporaryDirectory() as tmp:
            root, dest = os.path.join(tmp, "repo"), os.path.join(tmp, "stage")
            files = {
                "sfdx-project.json": json.dumps({"packageDirectories": [{"path": "packages/core"}]}),
                ".forceignore": "**/.gitkeep\n",
                "packages/core/main/default/classes/A.cls": FIXTURE,
                "packages/core/main/default/classes/A.cls-meta.xml": "\t<ApexClass>\n\t\t<x/>\n</ApexClass>\n",
                "packages/core/main/default/triggers/T.trigger": "\ttrigger T on Account (before insert) {\n\t}\n",
                "packages/core/main/default/lwc/x.js": "\tconst a = 1;\n",
                "packages/other/B.cls": "    class B {}\n",
            }
            for rel, body in files.items():
                path = os.path.join(root, rel)
                os.makedirs(os.path.dirname(path), exist_ok=True)
                with open(path, "w", encoding="utf-8", newline="") as handle:
                    handle.write(body)
            stats = strip.stage(root, dest)
            self.assertEqual(stats["apex_files"], 2)
            self.assertEqual(stats["saved"], strip.measure(root))
            for rel, body in files.items():
                staged = os.path.join(dest, rel)
                if rel.startswith("packages/other"):
                    self.assertFalse(os.path.exists(staged), "only package directories are staged")
                    continue
                with open(staged, encoding="utf-8", newline="") as handle:
                    text = handle.read()
                if rel.endswith((".cls", ".trigger")):
                    self.assertEqual(text, strip.strip_indent(body))
                else:
                    self.assertEqual(text, body, rel)

    def _stage_permission_files(self, namespace):
        group = (
            "<PermissionSetGroup>\n  <permissionSets>Own_Set</permissionSets>\n"
            "  <permissionSets>Other_Vendor_Set</permissionSets>\n"
            "  <mutingPermissionSets>Own_Set</mutingPermissionSets>\n</PermissionSetGroup>\n"
        )
        pset = (
            "<PermissionSet>\n  <externalCredentialPrincipal>Own_Cred-Principal</externalCredentialPrincipal>\n"
            "  <externalCredentialPrincipal>Their_Cred-Principal</externalCredentialPrincipal>\n</PermissionSet>\n"
        )
        files = {
            "sfdx-project.json": json.dumps({"namespace": namespace, "packageDirectories": [{"path": "packages/core"}]}),
            "packages/core/main/default/permissionsetgroups/G.permissionsetgroup-meta.xml": group,
            "packages/core/main/default/permissionsets/Own_Set.permissionset-meta.xml": pset,
            "packages/core/main/default/externalCredentials/Own_Cred.externalCredential-meta.xml": "<ExternalCredential/>\n",
        }
        with tempfile.TemporaryDirectory() as tmp:
            root, dest = os.path.join(tmp, "repo"), os.path.join(tmp, "stage")
            for rel, body in files.items():
                path = os.path.join(root, rel)
                os.makedirs(os.path.dirname(path), exist_ok=True)
                with open(path, "w", encoding="utf-8", newline="") as handle:
                    handle.write(body)
            stats = strip.stage(root, dest)
            staged = {}
            for rel in list(files)[1:3]:
                with open(os.path.join(dest, rel), encoding="utf-8", newline="") as handle:
                    staged[rel] = handle.read()
            return stats, files, staged

    def test_namespace_prefixes_only_own_permission_references(self):
        stats, _files, staged = self._stage_permission_files("ns")
        group, pset = staged.values()
        self.assertIn("<permissionSets>ns__Own_Set</permissionSets>", group)
        self.assertIn("<mutingPermissionSets>ns__Own_Set</mutingPermissionSets>", group)
        self.assertIn("<permissionSets>Other_Vendor_Set</permissionSets>", group)
        self.assertIn("<externalCredentialPrincipal>ns__Own_Cred-Principal</externalCredentialPrincipal>", pset)
        self.assertIn("<externalCredentialPrincipal>Their_Cred-Principal</externalCredentialPrincipal>", pset)
        self.assertEqual(stats["namespaced"], 2)

    def test_no_namespace_copies_permission_files_unchanged(self):
        stats, files, staged = self._stage_permission_files("")
        for rel, text in staged.items():
            self.assertEqual(text, files[rel], rel)
        self.assertEqual(stats["namespaced"], 0)

    def test_namespace_prefixes_own_fields_a_flow_assigns_on_its_record(self):
        flow = (
            "<Flow>\n  <assignments>\n    <assignmentItems>\n"
            "      <assignToReference>$Record.Due_Date__c</assignToReference>\n"
            "      <assignToReference>$Record.Other_Vendor__c</assignToReference>\n"
            "      <assignToReference>$Record.Name</assignToReference>\n"
            "      <assignToReference>varLocal</assignToReference>\n"
            "    </assignmentItems>\n  </assignments>\n"
            "  <formulas><expression>{!$Record__Prior.Due_Date__c} + {!$Setup.Control__c.Pause__c}</expression></formulas>\n"
            "  <start>\n    <object>Request__c</object>\n    <triggerType>RecordBeforeSave</triggerType>\n  </start>\n</Flow>\n"
        )
        files = {
            "packages/core/main/default/flows/F.flow-meta.xml": flow,
            "packages/core/main/default/objects/Request__c/fields/Due_Date__c.field-meta.xml": "<CustomField/>\n",
            "packages/core/main/default/objects/Control__c/fields/Pause__c.field-meta.xml": "<CustomField/>\n",
        }
        for namespace, expected in (("ns", "$Record.ns__Due_Date__c"), ("", "$Record.Due_Date__c")):
            with tempfile.TemporaryDirectory() as tmp:
                root, dest = os.path.join(tmp, "repo"), os.path.join(tmp, "stage")
                project = {"namespace": namespace, "packageDirectories": [{"path": "packages/core"}]}
                for rel, body in {"sfdx-project.json": json.dumps(project), **files}.items():
                    path = os.path.join(root, rel)
                    os.makedirs(os.path.dirname(path), exist_ok=True)
                    with open(path, "w", encoding="utf-8", newline="") as handle:
                        handle.write(body)
                strip.stage(root, dest)
                with open(os.path.join(dest, "packages/core/main/default/flows/F.flow-meta.xml"), encoding="utf-8") as handle:
                    staged = handle.read()
                self.assertIn(f"<assignToReference>{expected}</assignToReference>", staged, namespace)
                self.assertIn("<assignToReference>$Record.Other_Vendor__c</assignToReference>", staged)
                self.assertIn("<assignToReference>$Record.Name</assignToReference>", staged)
                self.assertIn("<assignToReference>varLocal</assignToReference>", staged)
                if namespace:
                    self.assertIn("{!$Record__Prior.ns__Due_Date__c} + {!$Setup.ns__Control__c.ns__Pause__c}", staged)
                if not namespace:
                    self.assertEqual(staged, flow)

    def test_repo_apex_stages_and_the_saving_is_large(self):
        self.assertGreater(strip.measure(REPO), 100_000)


if __name__ == "__main__":
    unittest.main()

import importlib.util
import json
import os
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
SPEC = importlib.util.spec_from_file_location(
    "check_test_standard_access", os.path.join(HERE, "..", "check-test-standard-access.py")
)
check = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(check)

HEAD = '<?xml version="1.0" encoding="UTF-8"?>\n<PermissionSet xmlns="http://soap.sforce.com/2006/04/metadata">\n'
TAIL = "</PermissionSet>\n"


def permission_set(*parts):
    return HEAD + "".join(parts) + TAIL


def object_grant(name, read=True, create=False, edit=False, delete=False, view_all=False, modify_all=False):
    flags = [
        ("allowCreate", create),
        ("allowDelete", delete),
        ("allowEdit", edit),
        ("allowRead", read),
        ("modifyAllRecords", modify_all),
        ("viewAllRecords", view_all),
    ]
    body = "".join("<%s>%s</%s>" % (tag, "true" if on else "false", tag) for tag, on in flags)
    return "<objectPermissions>%s<object>%s</object></objectPermissions>\n" % (body, name)


def field_grant(name, editable):
    return "<fieldPermissions><editable>%s</editable><field>%s</field><readable>true</readable></fieldPermissions>\n" % (
        "true" if editable else "false",
        name,
    )


def user_grant(name, on=True):
    return "<userPermissions><enabled>%s</enabled><name>%s</name></userPermissions>\n" % (
        "true" if on else "false",
        name,
    )


class CheckTestStandardAccessTest(unittest.TestCase):
    def test_only_standard_entries_are_kept_in_a_stable_order(self):
        source = permission_set(
            user_grant("ViewSetup"),
            user_grant("ViewRoles", on=False),
            object_grant("Contact", create=True, edit=True),
            object_grant("Account"),
            object_grant("Address__c", create=True),
            field_grant("Contact.Email", True),
            field_grant("Contact.Barn_Score__c", True),
            field_grant("Address__c.City__c", True),
            field_grant("Account.Phone", False),
        )
        self.assertEqual(
            [
                "object:Account:R",
                "object:Contact:RCE",
                "field:Account.Phone:R",
                "field:Contact.Email:RE",
                "user:ViewSetup",
            ],
            check.entries_from_xml(source),
        )

    def test_an_object_grant_with_no_flag_is_left_out(self):
        self.assertEqual([], check.entries_from_xml(permission_set(object_grant("Account", read=False))))

    def test_view_all_and_modify_all_are_flags(self):
        source = permission_set(object_grant("Contact", create=True, edit=True, delete=True, view_all=True, modify_all=True))
        self.assertEqual(["object:Contact:RCEDVM"], check.entries_from_xml(source))

    def test_render_lists_each_set_on_one_line_when_it_fits(self):
        rendered = check.render({"A_Set": ["object:Account:R", "user:ViewSetup"], "B_Set": ["user:RunReports"]})
        self.assertIn("public with sharing class StandardAccessNeeds {", rendered)
        self.assertIn("\t\t'A_Set' => new List<String>{ 'object:Account:R', 'user:ViewSetup' },\n", rendered)
        self.assertIn("\t\t'B_Set' => new List<String>{ 'user:RunReports' }\n\t};", rendered)
        self.assertNotIn(chr(0x2014), rendered)

    def test_render_puts_each_entry_on_its_own_line_past_the_print_width(self):
        entries = ["field:Contact.Field" + str(number) + ":RE" for number in range(8)]
        rendered = check.render({"Wide_Set": entries})
        self.assertIn("\t\t'Wide_Set' => new List<String>{\n\t\t\t'field:Contact.Field0:RE',\n", rendered)
        self.assertIn("\t\t\t'field:Contact.Field7:RE'\n\t\t}\n\t};", rendered)

    def test_declared_reads_every_package_directory_and_skips_custom_only_sets(self):
        with tempfile.TemporaryDirectory() as root:
            with open(os.path.join(root, "sfdx-project.json"), "w", encoding="utf-8") as handle:
                json.dump({"packageDirectories": [{"path": "packages/a"}, {"path": "packages/b"}]}, handle)
            for directory, name, body in [
                ("packages/a", "Staff", object_grant("Account")),
                ("packages/b", "Volunteers", user_grant("RunReports")),
                ("packages/b", "Custom_Only", object_grant("Shift__c")),
            ]:
                folder = os.path.join(root, directory, "main", "default", "permissionsets")
                os.makedirs(folder, exist_ok=True)
                with open(os.path.join(folder, name + check.SUFFIX), "w", encoding="utf-8") as handle:
                    handle.write(permission_set(body))
            self.assertEqual(
                {"Staff": ["object:Account:R"], "Volunteers": ["user:RunReports"]},
                check.declared(root),
            )

    def test_the_class_in_the_repo_mirrors_the_permission_sets(self):
        root = os.path.join(HERE, "..", "..", "..")
        with open(os.path.join(root, check.CLASS), encoding="utf-8") as handle:
            self.assertEqual(check.render(check.declared(root)), handle.read())


if __name__ == "__main__":
    unittest.main()

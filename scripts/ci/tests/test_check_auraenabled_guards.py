import importlib.util
import os
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
spec = importlib.util.spec_from_file_location("cag", os.path.join(HERE, "..", "check-auraenabled-guards.py"))
cag = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cag)

CONTROLLER = """public with sharing class Ctl {
 @AuraEnabled
 public static void go(Id recordId) {
  Svc.run(recordId);
 }
}"""


def index_of(*sources):
    index = {}
    for source in sources:
        text = cag.strip(source)
        index[cag.CLASS_NAME.search(text).group(1)] = cag.methods(text)[0]
    return index


def reached(*services):
    index = index_of(CONTROLLER, *services)
    body = index["Ctl"]["go"][0]
    return cag.followed_risks(index, "Ctl", body, cag.LEVELS, {("Ctl", "go")})


def service(body, extra=""):
    return "public with sharing class Svc {\n public static void run(Id recordId) {\n" + body + "\n }\n" + extra + "}"


class FollowedRisks(unittest.TestCase):
    def test_cross_class_system_mode_write_is_flagged(self):
        for write in (
            "update as system new Task__c(Id = recordId);",
            "Database.insert(rows, false, AccessLevel.SYSTEM_MODE);",
            "Database.update(\n  rows,\n  AccessLevel.SYSTEM_MODE\n );",
        ):
            self.assertEqual(reached(service(write)), {"system-mode write": "Svc.run"}, write)

    def test_cross_class_bulk_delete_is_flagged(self):
        found = reached(service("delete as user rows;"))
        self.assertEqual(found, {"bulk delete": "Svc.run"})

    def test_followed_two_classes_deep(self):
        writer = "public class Writer {\n public static void save(List<SObject> rows) {\n  insert as system rows;\n }\n}"
        found = reached(service("Writer.save(rows);"), writer)
        self.assertEqual(found, {"system-mode write": "Writer.save"})

    def test_stops_at_a_guarded_method(self):
        body = "if (!FeatureManagement.checkPermission('Manage_X')) { throw new X(); }\n update as system rows;"
        self.assertEqual(reached(service(body)), {})
        helper = (
            "\n private static void requireManager() {\n"
            "  if (!FeatureManagement.checkPermission('Manage_X')) { throw new X(); }\n }\n"
        )
        self.assertEqual(reached(service("requireManager(); delete as system rows;", helper)), {})

    def test_a_require_helper_that_checks_only_data_is_not_a_guard(self):
        helper = "\n private static void requireComplete(List<SObject> rows) {\n  if (rows.isEmpty()) { throw new X(); }\n }\n"
        found = reached(service("requireComplete(rows); delete as system rows;", helper))
        self.assertEqual(found, {"bulk delete": "Svc.run", "system-mode write": "Svc.run"})

    def test_a_require_helper_is_followed_into_another_class(self):
        perms = (
            "public class Perms {\n public static void requireWriter() {\n  requireManager();\n }\n"
            " private static void requireManager() {\n  if (!BarnCRMPermissions.canManage()) { throw new X(); }\n }\n}"
        )
        self.assertEqual(reached(service("Perms.requireWriter(); delete as system rows;"), perms), {})
        empty = "public class Perms {\n public static void requireWriter() { }\n}"
        self.assertNotEqual(reached(service("Perms.requireWriter(); delete as system rows;"), empty), {})

    def test_an_aura_method_guarded_only_by_a_data_check_is_flagged(self):
        controller = (
            "public with sharing class Ctl {\n @AuraEnabled\n public static void go(List<SObject> rows) {\n"
            "  requireComplete(rows);\n  Database.delete(rows, AccessLevel.USER_MODE);\n }\n"
            " private static void requireComplete(List<SObject> rows) { }\n}"
        )
        index = index_of(controller)
        self.assertFalse(cag.guarded(index["Ctl"]["go"][0], index, "Ctl", "go"))

    def test_user_mode_writes_and_system_mode_reads_are_not_followed(self):
        for body in (
            "update as user rows;",
            "Database.insert(rows, AccessLevel.USER_MODE);",
            "List<Task__c> t = [SELECT Id FROM Task__c WITH SYSTEM_MODE];",
            "String s = BulkDeleteService.OPERATION_DELETE;",
            "// update as system rows;",
        ):
            self.assertEqual(reached(service(body)), {}, body)

    def test_error_log_writer_is_not_followed(self):
        log = "public class ErrorLogWriter {\n public static void write(List<SObject> rows) {\n  insert as system rows;\n }\n}"
        self.assertEqual(reached(service("ErrorLogWriter.write(rows);"), log), {})

    def test_own_body_risks_unchanged(self):
        self.assertIn("system mode", cag.risks_of("x = [SELECT Id FROM A__c WITH SYSTEM_MODE];"))
        self.assertIn("bulk delete", cag.risks_of("BulkDeleteService.start(ids);"))
        self.assertEqual(cag.risks_of("String s = BulkDeleteService.OPERATION_DELETE;"), [])

    def test_a_metadata_deploy_behind_a_seam_is_followed(self):
        seam = (
            " private static Deployer deployer = new PlatformDeployer();\n"
            " private class PlatformDeployer implements Deployer {\n"
            "  public Id deploy(Metadata.DeployContainer c, Metadata.DeployCallback cb) {\n"
            "   return Metadata.Operations.enqueueDeployment(c, cb);\n  }\n }\n"
        )
        self.assertEqual(reached(service("deployer.deploy(container, null);", seam)), {"metadata deploy": "Svc.deploy"})

    def test_invocable_rest_and_global_methods_are_entry_points(self):
        source = (
            "global with sharing class Api {\n"
            " @InvocableMethod(label='Go')\n public static void act(List<Id> ids) { }\n"
            " @HttpPost\n global static void receive() { }\n"
            " global static void recalculate(Set<Id> ids) { }\n"
            " public static void helper() { }\n}"
        )
        self.assertEqual(cag.methods(cag.strip(source))[1], {"act", "receive", "recalculate"})


if __name__ == "__main__":
    unittest.main()

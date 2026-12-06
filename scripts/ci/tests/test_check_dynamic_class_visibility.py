import importlib.util
import os
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import apex_visibility as av  # noqa: E402

spec = importlib.util.spec_from_file_location("cdcv", os.path.join(HERE, "..", "check-dynamic-class-visibility.py"))
cdcv = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cdcv)

DEPS = {"core": set(), "giving": {"core"}}
RESOLVER = """
public with sharing class Extensions {
    // 'Commented' is not a lookup
    private static final List<String> NAMES = new List<String>{ 'GoodExtension', 'BareExtension' };
    public static Object build(String name) {
        return NamespaceUtil.resolveType(name).newInstance();
    }
}
"""
GOOD = """
@NamespaceAccessible
public with sharing class GoodExtension {
    @NamespaceAccessible
    public GoodExtension() {
        return;
    }
}
"""
BARE = "@NamespaceAccessible\npublic with sharing class BareExtension {\n    public void run() {}\n}\n"
HANDLER = "public with sharing class GiftHandler extends TriggerHandler {\n    public GiftHandler() {}\n}\n"
CORE_HANDLER = "public with sharing class AccountHandler extends TriggerHandler {\n}\n"
COMMENTED = "public with sharing class Commented {\n}\n"


def build(extra=None):
    sources = {
        "packages/core/main/default/classes/Extensions.cls": RESOLVER,
        "packages/core/main/default/classes/AccountHandler.cls": CORE_HANDLER,
        "packages/giving/main/default/classes/GoodExtension.cls": GOOD,
        "packages/giving/main/default/classes/BareExtension.cls": BARE,
        "packages/giving/main/default/classes/GiftHandler.cls": HANDLER,
        "packages/giving/main/default/classes/Commented.cls": COMMENTED,
    }
    sources.update(extra or {})
    return av.Index(sources, DEPS)


def flagged(index, handlers=()):
    return sorted(message.split(" ")[0] for _, message in cdcv.problems(index, list(handlers)))


class DynamicClassVisibility(unittest.TestCase):
    def test_resolver_literals_need_an_annotated_constructor(self):
        self.assertEqual(flagged(build()), ["BareExtension"])

    def test_registry_handler_needs_class_and_constructor_annotation(self):
        found = cdcv.problems(build(), [("x.md-meta.xml", "GiftHandler")])
        names = [m for _, m in found if m.startswith("GiftHandler")]
        self.assertEqual(len(names), 1)
        self.assertIn("class is not @NamespaceAccessible", names[0])
        self.assertIn("no-argument constructor", names[0])

    def channel_flagged(self, sources):
        index = build(sources)
        found = cdcv.problems(index, [], av.by_name_channels(index, "/nonexistent-root"))
        # One finding per naming site; the tests ask which classes are flagged.
        return sorted({message.split(" ")[0] for _, message in found if "BareExtension" not in message})

    def test_payment_listener_constant_is_resolved_and_checked(self):
        listener = "public with sharing class PayListener {\n    public PayListener() {}\n}\n"
        starter = (
            "public with sharing class Starter {\n"
            "    public static final String LISTENER = 'PayListener';\n"
            "    public static Object start() {\n"
            "        // 'listener' => 'Commented'\n"
            "        return new Map<String, Object>{ 'listener' => LISTENER };\n"
            "    }\n"
            "}\n"
        )
        other = (
            "public with sharing class Other {\n"
            "    public static Object start() {\n"
            "        return new Map<String, Object>{ 'listener' => Starter.LISTENER };\n"
            "    }\n"
            "}\n"
        )
        sources = {
            "packages/giving/main/default/classes/PayListener.cls": listener,
            "packages/giving/main/default/classes/Starter.cls": starter,
            "packages/giving/main/default/classes/Other.cls": other,
        }
        self.assertEqual(self.channel_flagged(sources), ["PayListener"])
        annotated = "@NamespaceAccessible\npublic with sharing class PayListener {\n    @NamespaceAccessible\n    public PayListener() {}\n}\n"
        sources["packages/giving/main/default/classes/PayListener.cls"] = annotated
        self.assertEqual(self.channel_flagged(sources), [])

    def test_export_finish_class_argument_is_checked(self):
        finish = "public with sharing class SendFinish {\n    public SendFinish() {}\n}\n"
        caller = (
            "public with sharing class Sender {\n"
            "    public static void go() {\n"
            "        OffPlatformSendBatch.start(jobId, ids, SendFinish.class);\n"
            "        FindExportBatch.forBackup(a, b, c, d, e, SendFinish.class);\n"
            "        String n = ExportFinish.nameOf(SendFinish.class);\n"
            "    }\n"
            "}\n"
        )
        sources = {
            "packages/giving/main/default/classes/SendFinish.cls": finish,
            "packages/giving/main/default/classes/Sender.cls": caller,
        }
        self.assertEqual(self.channel_flagged(sources), ["SendFinish"])

    def test_migration_kit_rows_are_read(self):
        import tempfile

        row = (
            '<?xml version="1.0" encoding="UTF-8"?>\n<CustomMetadata xmlns="http://soap.sforce.com/2006/04/metadata">\n'
            "    <values><field>Extension_Class__c</field><value xsi:type=\"xsd:string\" "
            'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:xsd="http://www.w3.org/2001/XMLSchema">'
            "KitClass</value></values>\n</CustomMetadata>\n"
        )
        with tempfile.TemporaryDirectory() as root:
            folder = os.path.join(root, "packages/giving/main/default/customMetadata")
            os.makedirs(folder)
            with open(os.path.join(folder, "Migration_Kit.Mine.md-meta.xml"), "w", encoding="utf-8") as f:
                f.write(row)
            self.assertEqual([n for _, n in av.migration_kit_classes(root)], ["KitClass"])
            kit = "public with sharing class KitClass {\n}\n"
            index = build({"packages/giving/main/default/classes/KitClass.cls": kit})
            found = cdcv.problems(index, [], av.by_name_channels(index, root))
            self.assertEqual([m.split(" ")[0] for _, m in found if m.startswith("KitClass")], ["KitClass"])

    def test_same_package_and_unknown_names_pass(self):
        self.assertEqual(flagged(build(), [("x", "AccountHandler"), ("y", "NoSuchClass")]), ["BareExtension"])

    def test_comment_apostrophe_does_not_hide_literals(self):
        resolver = RESOLVER.replace("// 'Commented' is not a lookup", "// a module's class")
        index = build({"packages/core/main/default/classes/Extensions.cls": resolver})
        self.assertEqual(flagged(index), ["BareExtension"])

    def test_argument_constructor_does_not_count(self):
        bare = BARE.replace("    public void run() {}", "    @NamespaceAccessible\n    public BareExtension(String x) {}")
        index = build({"packages/giving/main/default/classes/BareExtension.cls": bare})
        self.assertEqual(flagged(index), ["BareExtension"])

    def test_test_classes_are_not_resolvers(self):
        test_resolver = "@IsTest\nprivate class ExtensionsTest {\n    static void t() { Type.forName('BareExtension'); }\n}\n"
        index = build(
            {
                "packages/core/main/default/classes/Extensions.cls": "public with sharing class Extensions {\n}\n",
                "packages/core/main/default/classes/ExtensionsTest.cls": test_resolver,
            }
        )
        self.assertEqual(flagged(index), [])


if __name__ == "__main__":
    unittest.main()

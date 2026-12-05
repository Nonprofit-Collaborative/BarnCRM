import importlib.util
import os
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("capt", os.path.join(HERE, "..", "check-aura-param-types.py"))
capt = importlib.util.module_from_spec(spec)
spec.loader.exec_module(capt)


def found(*sources):
    classes = [(f"{name}.cls", name, capt.strip(code)) for name, code in sources]
    return capt.findings(classes, capt.custom_types(classes))


CONTROLLER = (
    "public with sharing class Ctl {\n"
    " public class Draft { @AuraEnabled public String name; }\n"
    " @AuraEnabled\n public static Id save(Draft draft, Boolean now) { return null; }\n"
    " @AuraEnabled(cacheable=true)\n public static String rows(Id parentId,\n  List<Ctl.Draft> rows) { return null; }\n"
    " @AuraEnabled\n public static String ok(String draftJson, Map<String, Object> values, List<Id> ids) { return null; }\n"
    " @AuraEnabled\n public static String record(Account account) { return null; }\n"
    "}"
)


class AuraParamTypes(unittest.TestCase):
    def test_flags_inner_class_and_list_of_one(self):
        self.assertEqual(sorted(found(("Ctl", CONTROLLER))), ["Ctl.rows", "Ctl.save"])

    def test_flags_a_top_level_class_of_another_file(self):
        other = ("Helper", "public class Helper { public String a; }")
        src = ("Caller", "public class Caller {\n @AuraEnabled\n public static void go(Map<String, Helper> byKey) {}\n}")
        self.assertEqual(list(found(other, src)), ["Caller.go"])

    def test_ignores_methods_that_are_not_aura_enabled(self):
        src = ("Svc", "public class Svc {\n public class In {}\n public static void go(In value) {}\n}")
        self.assertEqual(found(src), {})


if __name__ == "__main__":
    unittest.main()

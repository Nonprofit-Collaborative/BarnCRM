import importlib.util
import os
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("clp", os.path.join(HERE, "..", "check-label-protection.py"))
clp = importlib.util.module_from_spec(spec)
spec.loader.exec_module(clp)

LABELS = "packages/core/main/default/labels/A.labels-meta.xml"


def label(name, protected=None):
    prot = "" if protected is None else f"<protected>{protected}</protected>"
    return f"<labels><fullName>{name}</fullName>{prot}<value>x</value></labels>"


class CheckLabelProtection(unittest.TestCase):
    def test_unprotected_label_used_by_another_package_passes(self):
        sources = {LABELS: label("Core_Shared", "false"), "packages/giving/main/default/classes/G.cls": "Label.Core_Shared"}
        self.assertEqual(clp.check(sources), [])

    def test_unprotected_label_used_only_in_its_package_fails(self):
        sources = {LABELS: label("Core_Own", "false"), "packages/core/main/default/classes/C.cls": "Label.Core_Own"}
        self.assertEqual(clp.check(sources), [(LABELS, "Core_Own")])

    def test_protected_and_default_labels_pass(self):
        sources = {LABELS: label("A", "true") + label("B")}
        self.assertEqual(clp.check(sources), [])

    def test_a_name_that_only_contains_the_label_name_does_not_count(self):
        sources = {LABELS: label("Core_X", "false"), "packages/giving/main/default/classes/G.cls": "Label.Core_X2"}
        self.assertEqual(clp.check(sources), [(LABELS, "Core_X")])


if __name__ == "__main__":
    unittest.main()

import importlib.util
import os
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
os.chdir(ROOT)
spec = importlib.util.spec_from_file_location("ccm", os.path.join(HERE, "..", "check-custom-metadata.py"))
ccm = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ccm)


def row(shown_when=""):
    text = ""
    if shown_when:
        text = f"<field>Shown_When__c</field><value>{shown_when}</value>"
    return ("record", text)


class ShownWhenLoops(unittest.TestCase):
    def test_two_rows_naming_each_other_are_a_loop(self):
        rows = {"A": row("B=true"), "B": row("A=true"), "C": row("A=true")}
        problems = ccm.shown_when_loops(rows)
        self.assertEqual(len(problems), 1)
        self.assertIn("A -> B -> A", problems[0])

    def test_a_longer_loop_and_a_chain_without_one(self):
        self.assertEqual(len(ccm.shown_when_loops({"A": row("B=x"), "B": row("C=x"), "C": row("A=x")})), 1)
        self.assertEqual(ccm.shown_when_loops({"A": row(), "B": row("A=true"), "C": row("B=true|A=true")}), [])

    def test_a_row_naming_itself_is_left_to_the_own_name_check(self):
        self.assertEqual(ccm.shown_when_loops({"A": row("A=true")}), [])


class ClosedBoxes(unittest.TestCase):
    def test_reads_the_list_from_the_console_with_its_constants(self):
        with tempfile.NamedTemporaryFile("w", suffix=".js", delete=False) as handle:
            handle.write(
                "export const LIMITS_BOX = 'Limits and Retention';\n"
                "export const CLOSED_BOXES = [LIMITS_BOX, 'Request Due Dates'];\n"
            )
        try:
            self.assertEqual(ccm.closed_boxes(handle.name), {"Limits and Retention", "Request Due Dates"})
        finally:
            os.unlink(handle.name)

    def test_the_shipped_list_includes_limits_and_retention(self):
        self.assertIn("Limits and Retention", ccm.CLOSED_BOXES)


class KeyAsId(unittest.TestCase):
    def test_flags_a_lookup_by_settings_field(self):
        for line in (
            "this.pending = { ...this.pending, [setting.key]: value };",
            "const value = this.pending[setting.key];",
            "hidden.add(setting.key);",
            "return this.hiddenRowKeys.has(setting.key);",
            "(candidate) => candidate.key === key",
        ):
            self.assertTrue(ccm.KEY_AS_ID.search(line), line)

    def test_leaves_row_ids_and_other_uses_of_key_alone(self):
        for line in (
            "hidden.add(rowId(setting));",
            "(candidate) => candidate.dataset.key === key",
            "return Boolean(panelRowFor(section, setting.key));",
            "key: setting.key,",
            "setupUrl: setupValuePath(setting.key)",
        ):
            self.assertFalse(ccm.KEY_AS_ID.search(line), line)


if __name__ == "__main__":
    unittest.main()

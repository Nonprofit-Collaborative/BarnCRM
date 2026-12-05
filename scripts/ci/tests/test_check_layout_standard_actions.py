import importlib.util
import os
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
SPEC = importlib.util.spec_from_file_location(
    "check_layout_standard_actions", os.path.join(HERE, "..", "check-layout-standard-actions.py")
)
check = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(check)

PLATFORM_ITEM = (
    "<platformActionListItems>\n"
    "  <actionName>{}</actionName>\n"
    "  <actionType>QuickAction</actionType>\n"
    "  <sortOrder>4</sortOrder>\n"
    "</platformActionListItems>\n"
)


class CheckLayoutStandardActionsTest(unittest.TestCase):
    def test_each_platform_action_fails(self):
        for action in ("LogACall", "NewTask", "NewEvent"):
            problems = check.check_sources({"packages/x/main/default/layouts/A-B.layout-meta.xml": PLATFORM_ITEM.format(action)})
            self.assertEqual(1, len(problems), action)
            self.assertIn("A-B.layout-meta.xml:2", problems[0])
            self.assertIn(action, problems[0])

    def test_a_quick_action_list_item_fails(self):
        problems = check.check_sources(
            {"packages/x/main/default/layouts/A-B.layout-meta.xml": "<quickActionListItems>\n<quickActionName>NewTask</quickActionName>\n</quickActionListItems>"}
        )
        self.assertEqual(1, len(problems))
        self.assertIn("NewTask", problems[0])

    def test_other_actions_pass(self):
        problems = check.check_sources(
            {
                "packages/x/main/default/layouts/A-B.layout-meta.xml": PLATFORM_ITEM.format("Edit")
                + PLATFORM_ITEM.format("Account.Log_Interaction")
                + PLATFORM_ITEM.format("NewTaskCustom")
            }
        )
        self.assertEqual([], problems)


if __name__ == "__main__":
    unittest.main()

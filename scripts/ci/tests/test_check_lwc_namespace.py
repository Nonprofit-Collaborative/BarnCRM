import importlib.util
import os
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
SPEC = importlib.util.spec_from_file_location(
    "check_lwc_namespace", os.path.join(HERE, "..", "check-lwc-namespace.py")
)
check = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(check)

LWC = "packages/x/main/default/lwc/foo/foo"


class CheckLwcNamespaceTest(unittest.TestCase):
    def literals(self, sources):
        return sorted(literal for _, _, literal in check.check_sources(sources))

    def test_names_handed_to_the_platform_fail(self):
        source = "\n".join(
            [
                "const TICKET_FIELDS = ['Name', 'Price__c',",
                "  'Active__c'];",
                "const GRANT_OBJECT = 'Grant__c';",
                "open({ objectApiName: 'Ticket_Type__c', defaults: { Event__c: id } });",
                "const label = info.fields.Void_Reason__c;",
                "const QUERY = gql`query { uiapi { query { Fund__c { edges } ${OTHER} } } }`;",
            ]
        )
        self.assertEqual(
            ["Active__c", "Event__c", "Fund__c", "Grant__c", "Price__c", "Ticket_Type__c", "Void_Reason__c"],
            self.literals({LWC + ".js": source}),
        )

    def test_template_attributes_fail(self):
        html = '<lightning-input-field field-name="Amount__c"></lightning-input-field>'
        self.assertEqual(["Amount__c"], self.literals({LWC + ".html": html}))

    def test_schema_imports_plain_keys_comments_and_tests_pass(self):
        source = "\n".join(
            [
                "import PRICE from '@salesforce/schema/Ticket_Type__c.Price__c';",
                "const TICKET_FIELDS = ['Name', PRICE.fieldApiName];",
                "const LABEL_KEYS = { a: 'Ticket_Type__c' };",
                "// objectApiName: 'Grant__c'",
                "open({ defaults: { [EVENT.fieldApiName]: id } });",
                "iconFor('Grant__c');",
            ]
        )
        self.assertEqual([], self.literals({LWC + ".js": source}))
        self.assertEqual(
            [],
            self.literals({"packages/x/main/default/lwc/foo/__tests__/foo.test.js": "x({ objectApiName: 'A__c' })"}),
        )

    def test_allowlist_and_stale_entries(self):
        problems = [(LWC + ".js", 3, "A__c")]
        failures, stale = check.evaluate(problems, {(LWC + ".js", "A__c"), (LWC + ".js", "B__c")})
        self.assertEqual([], failures)
        self.assertEqual([(LWC + ".js", "B__c")], stale)

    def test_dynamic_c_imports_fail(self):
        source = "\n".join(
            [
                "import Panel from 'c/panel';",
                "const a = import('c/accessManager');",
                'const b = import( "c/moduleManager");',
                "// import('c/inAComment')",
                "const c = import('lightning/button');",
            ]
        )
        self.assertEqual(
            [(LWC + ".js", 2), (LWC + ".js", 3)],
            check.dynamic_c_imports(
                {
                    LWC + ".js": source,
                    "packages/x/main/default/lwc/foo/__tests__/foo.test.js": "import('c/x');",
                }
            ),
        )


if __name__ == "__main__":
    unittest.main()

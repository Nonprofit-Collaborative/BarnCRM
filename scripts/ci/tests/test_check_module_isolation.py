import contextlib
import importlib.util
import io
import json
import os
import shutil
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("cmi", os.path.join(HERE, "..", "check-module-isolation.py"))
cmi = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cmi)

PROJECT = {
    "packageDirectories": [
        {"path": "packages/core", "package": "Core"},
        {"path": "packages/giving", "package": "Giving", "dependencies": [{"package": "Core"}]},
        {"path": "packages/events", "package": "Events", "dependencies": [{"package": "Core"}]},
    ]
}
GIVING = "packages/giving/main/default"
EVENTS = "packages/events/main/default"
BASE = {
    "sfdx-project.json": json.dumps(PROJECT),
    "packages/core/main/default/classes/Hub.cls": "public with sharing class Hub {}",
    f"{GIVING}/classes/GiftService.cls": "public with sharing class GiftService {}",
    f"{GIVING}/objects/Gift__c/Gift__c.object-meta.xml": "<CustomObject/>",
    f"{GIVING}/objects/Contact/fields/Donor_Level__c.field-meta.xml": "<CustomField/>",
    f"{GIVING}/lwc/giftCard/giftCard.js": "export default class GiftCard {}",
    f"{GIVING}/flexipages/Gift_Record_Page.flexipage-meta.xml": "<FlexiPage/>",
}


class ModuleIsolation(unittest.TestCase):
    def run_check(self, extra):
        root = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, root)
        for rel, text in {**BASE, **extra}.items():
            path = os.path.join(root, rel)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, "w", encoding="utf-8") as f:
                f.write(text)
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            status = cmi.main(root)
        return status, [line.split(": ", 1)[1] for line in out.getvalue().splitlines() if ".cls:" in line or ".js:" in line or ".html:" in line or ".xml:" in line]

    def test_core_and_seams_found_by_name_pass(self):
        apex = (
            "public with sharing class EventGifts {\n"
            "  // GiftService is reached through Core's seam\n"
            "  Object a = Type.forName('GiftService');\n"
            "  Object b = Schema.getGlobalDescribe().get('Gift__c');\n"
            "  Hub h;\n}"
        )
        status, found = self.run_check({f"{EVENTS}/classes/EventGifts.cls": apex})
        self.assertEqual((status, found), (0, []))

    def test_each_kind_of_reference_to_a_sibling_fails(self):
        apex = (
            "public with sharing class EventGifts {\n"
            "  GiftService s;\n"
            "  List<Gift__c> gifts = [SELECT Id FROM Gift__c];\n"
            "  Object x = [SELECT Donor_Level__c FROM Contact];\n}"
        )
        js = "import card from 'c/giftCard';\nimport LEVEL from '@salesforce/schema/Contact.Donor_Level__c';\nconst label = 'Gift__c';\n"
        html = "<template><c-gift-card></c-gift-card></template>"
        page = "<CustomApplication><actionOverrides><content>Gift_Record_Page</content></actionOverrides></CustomApplication>"
        status, found = self.run_check(
            {
                f"{EVENTS}/classes/EventGifts.cls": apex,
                f"{EVENTS}/lwc/eventGifts/eventGifts.js": js,
                f"{EVENTS}/lwc/eventGifts/eventGifts.html": html,
                f"{EVENTS}/applications/Events.app-meta.xml": page,
                f"{EVENTS}/lwc/eventGifts/__tests__/eventGifts.test.js": "GiftService",
            }
        )
        self.assertEqual(status, 1)
        self.assertEqual(
            sorted(found),
            [
                "events names the Apex class GiftService of giving",
                "events names the Lightning page Gift_Record_Page of giving",
                "events names the component c-gift-card of giving",
                "events names the component c/giftCard of giving",
                "events names the field Contact.Donor_Level__c of giving",
                "events names the field Donor_Level__c of giving",
                "events names the object Gift__c of giving",
            ],
        )


if __name__ == "__main__":
    unittest.main()

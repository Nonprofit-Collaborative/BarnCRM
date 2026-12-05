import importlib.util
import json
import os
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("cuna", os.path.join(HERE, "..", "check-unused-namespace-accessible.py"))
cuna = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cuna)

CORE = """
@NamespaceAccessible
public with sharing class CoreService {
    @NamespaceAccessible
    public static final String USED_CONSTANT = 'a';

    @NamespaceAccessible
    public static final String LONELY_CONSTANT = 'b';

    @NamespaceAccessible
    public static Shape describe() {
        return new Shape();
    }

    @NamespaceAccessible
    public class Shape {
        @NamespaceAccessible
        public Boolean wide;
    }

    @NamespaceAccessible
    public class Hidden {
        @NamespaceAccessible
        public Integer depth;
    }
}
"""
INTERNAL = """
@NamespaceAccessible
public with sharing class InternalOnly {
    @NamespaceAccessible
    public InternalOnly() {
        return;
    }

    @NamespaceAccessible
    public static void run() {
        return;
    }
}
"""
CALLER = """
public with sharing class GiftCaller {
    public static Boolean check() {
        return CoreService.USED_CONSTANT == 'a' && CoreService.describe().wide;
    }
}
"""
SETUP = """
@NamespaceAccessible
public with sharing class GivingPostInstall {
    @NamespaceAccessible
    public GivingPostInstall() {
        return;
    }
}
"""
LEAF = """
@NamespaceAccessible
public with sharing class GiftPosting {
    @NamespaceAccessible
    public static void post() {
        return;
    }
}
"""


class UnusedTest(unittest.TestCase):
    def run_on(self, files):
        with tempfile.TemporaryDirectory() as root:
            project = {
                "packageDirectories": [
                    {"path": "packages/core", "package": "Core"},
                    {"path": "packages/giving", "package": "Giving", "dependencies": [{"package": "Core"}]},
                ]
            }
            with open(os.path.join(root, "sfdx-project.json"), "w", encoding="utf-8") as f:
                json.dump(project, f)
            for path, text in files.items():
                full = os.path.join(root, path)
                os.makedirs(os.path.dirname(full), exist_ok=True)
                with open(full, "w", encoding="utf-8") as f:
                    f.write(text)
            return {q for _, _, q in cuna.unused(root)}

    def test_reports_only_what_no_other_package_names(self):
        classes = "main/default/classes/"
        found = self.run_on(
            {
                f"packages/core/{classes}CoreService.cls": CORE,
                f"packages/core/{classes}InternalOnly.cls": INTERNAL,
                f"packages/giving/{classes}GiftCaller.cls": CALLER,
                f"packages/giving/{classes}GivingPostInstall.cls": SETUP,
                f"packages/giving/{classes}GiftPosting.cls": LEAF,
            }
        )
        self.assertEqual(
            found,
            {
                "CoreService.LONELY_CONSTANT",
                "CoreService.Hidden",
                "CoreService.Hidden.depth",
                "InternalOnly",
                "InternalOnly.InternalOnly",
                "InternalOnly.run",
                "GiftPosting",
                "GiftPosting.post",
            },
        )

    def test_a_type_in_a_kept_signature_stays(self):
        # Shape is named only in describe()'s signature, which GiftCaller keeps.
        classes = "main/default/classes/"
        caller = CALLER.replace("CoreService.describe().wide", "CoreService.describe() != null")
        found = self.run_on(
            {
                f"packages/core/{classes}CoreService.cls": CORE,
                f"packages/giving/{classes}GiftCaller.cls": caller,
            }
        )
        self.assertNotIn("CoreService.Shape", found)
        self.assertIn("CoreService.Shape.wide", found)


if __name__ == "__main__":
    unittest.main()

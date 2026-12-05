import importlib.util
import os
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("coc", os.path.join(HERE, "..", "check-custom-object-count.py"))
coc = importlib.util.module_from_spec(spec)
spec.loader.exec_module(coc)

OBJ = "packages/{}/main/default/objects/{}"


class CountObjects(unittest.TestCase):
    def test_counts_each_name_once_and_skips_other_kinds(self):
        paths = [
            OBJ.format("core", "A__c"),
            OBJ.format("giving", "A__c"),
            OBJ.format("giving", "B__c"),
            OBJ.format("core", "C__mdt"),
            OBJ.format("core", "D__e"),
            OBJ.format("core", "Account"),
        ]
        owner, per_package = coc.count(paths)
        self.assertEqual(sorted(owner), ["A__c", "B__c"])
        self.assertEqual(per_package, {"core": 1, "giving": 1})


if __name__ == "__main__":
    unittest.main()

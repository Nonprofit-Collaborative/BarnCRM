/**
 * OrgOptimizerObjectChecks: objects near their custom field limit and record types no record
 * uses, over BarnCRM's own objects plus Account and Contact, read as the person.
 */
@IsTest(testFor='ApexClass:OrgOptimizerObjectChecks')
private class OrgOptimizerObjectChecksTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	@IsTest
	static void listsAnObjectAtItsFieldLimitAndNotOneFarBelowIt() {
		System.runAs(TestUsers.admin()) {
			OrgOptimizerObjectChecks.fieldLimitOverride = 1;
			OrgOptimizerSetupController.Finding near = OrgOptimizerObjectChecks.nearFieldLimit();

			Assert.isFalse(near.failed, 'Describes are always readable.');
			// Only the org's own fields count. With no namespace BarnCRM's Account fields are
			// the org's own; with one they are packaged, and Account may have none of its own.
			Integer ownOnAccount = 0;
			for (String name : Schema.SObjectType.Account.fields.getMap().keySet()) {
				if (name.endsWith('__c') && name.countMatches('__') == 1) {
					ownOnAccount++;
				}
			}
			Boolean accountNamed = String.join(near.examples, '|')
				.contains(Account.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getLabel());
			if (ownOnAccount >= 1) {
				Assert.isTrue(near.count >= 1, 'Account has a custom field of its own.');
				Assert.isTrue(accountNamed, 'Account is named: ' + near.examples);
			} else {
				Assert.isFalse(accountNamed, 'Packaged fields are not counted: ' + near.examples);
			}

			OrgOptimizerObjectChecks.fieldLimitOverride = 100000;
			Assert.areEqual(0, OrgOptimizerObjectChecks.nearFieldLimit().count, 'Nothing is near an enormous limit.');
		}
	}

	@IsTest
	static void listsAnAccountRecordTypeNoRecordUsesUntilOneDoes() {
		System.runAs(TestUsers.admin()) {
			OrgOptimizerSetupController.Finding before = OrgOptimizerObjectChecks.unusedRecordTypes();
			Assert.isFalse(before.failed, 'Record types are readable by an administrator.');
			Integer unusedBefore = before.count;
			Assert.isTrue(unusedBefore >= 1, 'With no records, the Household type is unused.');

			Database.insert(HouseholdTestDataFactory.newHousehold('The Used Household'), AccessLevel.SYSTEM_MODE);

			OrgOptimizerSetupController.Finding after = OrgOptimizerObjectChecks.unusedRecordTypes();
			Assert.areEqual(unusedBefore - 1, after.count, 'A household now uses its type.');
			Assert.isTrue(after.examples.size() <= 5, 'At most five examples.');
		}
	}
}

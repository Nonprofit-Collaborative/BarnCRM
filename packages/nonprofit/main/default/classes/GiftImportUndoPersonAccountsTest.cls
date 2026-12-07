/**
 * Undoing a gift import that created person accounts: the same undo as `GiftImportUndoTest`
 * where people are stored as accounts. A Platform only org
 * has none, so there the setup imports nothing and the test returns at once: the
 * contact shape is covered by `GiftImportUndoTest`.
 */
@IsTest(testFor='ApexClass:GiftImportProcessor')
private class GiftImportUndoPersonAccountsTest {
	// Totals are recalculated in the save, and person account orgs keep households by membership
	// record, in every test: a store value lasts one transaction.
	static {
		RollupTestSupport.recalculateInTheSave();
		if (personAccountsOrg()) {
			HouseholdTestDataFactory.settings(HouseholdTestDataFactory.MODE_JUNCTION);
		}
	}

	private static Boolean personAccountsOrg() {
		return OrgShapeDetector.hasPersonAccounts() == true && OrgShapeDetector.creatablePersonRecordTypeId() != null;
	}

	@TestSetup
	static void importDonors() {
		GiftImportUndoTest.createUsers();
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			if (personAccountsOrg()) {
				HouseholdTestDataFactory.settings(HouseholdTestDataFactory.MODE_JUNCTION);
				GiftImportUndoTest.imported(ImportTemplateService.PERSON_MODE_PERSON_ACCOUNTS);
			}
		}
	}

	@IsTest
	static void undoingRemovesPersonAccountsWhoseTotalsTheUndoRecalculated() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			if (!personAccountsOrg()) {
				return;
			}
			Id batchId = GiftImportUndoTest.batch().Id;
			Set<Id> personTypes = OrgShapeDetector.personAccountRecordTypeIds();
			Assert.areEqual(
				3,
				[
					SELECT COUNT()
					FROM Account
					WHERE Created_By_Data_Job__c = :batchId AND RecordTypeId IN :personTypes
				],
				'Three person accounts were imported.'
			);

			GiftImportUndoTest.undo(batchId);

			Assert.areEqual(
				0,
				GiftImportUndoTest.taggedLeft(batchId),
				'Every person and household the import made goes.'
			);
		}
	}
}

/**
 * The nightly donor level and score pass writes only the values it changed: a donor whose level and scores did not move is not written at all, and one that moved
 * goes out as its Id and the changed fields only.
 */
@IsTest(testFor='ApexClass:DonorLevelWriter')
private class DonorLevelWriterTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith('Fundraising_Admin');
	}

	@IsTest
	static void onlyChangedValuesOfChangedRecordsAreWritten() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact still = TestDataFactory.person(new Contact(LastName = 'Nguyen', RFM_Score__c = 3));
			Contact moved = TestDataFactory.person(new Contact(LastName = 'Okafor', RFM_Score__c = 3));
			// The score is the nightly pass's to write, in system mode, as here.
			insert as system new List<Contact>{ still, moved };
			List<Contact> read = [
				SELECT Id, LastName, RFM_Score__c, Account.Name
				FROM Contact
				WHERE Id IN :new List<Id>{ still.Id, moved.Id }
				ORDER BY LastName
			];
			Map<Id, SObject> before = new Map<Id, SObject>();
			for (Contact record : read) {
				before.put(record.Id, record.clone(true, true, true, true));
			}
			read[1].RFM_Score__c = 5;

			List<SObject> slim = DonorLevelWriter.changedOnly(read, before);
			Integer written = DonorLevelWriter.saveChanged(read, before);

			Assert.areEqual(1, slim.size(), 'The donor that did not move is not written.');
			Map<String, Object> fields = slim[0].getPopulatedFieldsAsMap();
			Assert.areEqual(2, fields.size(), 'Its Id and the one changed value: ' + fields);
			// Populated fields are keyed by the full API name, namespace prefix included.
			String scoreField = Contact.RFM_Score__c.getDescribe().getName();
			Assert.areEqual(5, ((Decimal) fields.get(scoreField)).intValue(), 'New score.');
			Assert.areEqual(1, written, 'One record written.');
		}
	}

	private static String phoneOf(Id contactId) {
		return [SELECT Phone FROM Contact WHERE Id = :contactId].Phone;
	}

	/**
	 * The preferred phone copy stands for every automation that reacts to a person's edits: it
	 * corrects a stale Phone on any save it runs on, so a Phone still stale says it did not run.
	 */
	@IsTest
	static void aLevelWriteRunsOnlyTheAutomationsThatReadTotals() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact donor = TestDataFactory.person(
				new Contact(
					FirstName = 'Ada',
					LastName = 'Okafor',
					MobilePhone = '503-555-0102',
					Preferred_Phone__c = 'Mobile'
				)
			);
			insert donor;
			TriggerDispatcher.startRollupWrite();
			update as system new Contact(Id = donor.Id, Phone = '503-555-0199');
			TriggerDispatcher.endRollupWrite();
			Assert.areEqual('503-555-0199', phoneOf(donor.Id), 'The Phone starts out stale.');

			Test.startTest();
			DonorLevelWriter.save(new List<SObject>{ new Contact(Id = donor.Id, RFM_Score__c = 5) });
			String afterLevelWrite = phoneOf(donor.Id);
			Boolean threw = false;
			try {
				DonorLevelWriter.save(
					new List<SObject>{ TestDataFactory.person(new Contact(LastName = 'Unsaved', RFM_Score__c = 5)) }
				);
			} catch (DmlException noId) {
				threw = true;
			}
			update as system new Contact(Id = donor.Id, Title = 'Trustee');
			Test.stopTest();

			Assert.areEqual('503-555-0199', afterLevelWrite, 'The level write left the phone copy alone.');
			Assert.isTrue(threw, 'A write that fails still says so.');
			Assert.areEqual(
				'503-555-0102',
				phoneOf(donor.Id),
				'An edit after it, and after a failed one, runs every automation again.'
			);
		}
	}
}

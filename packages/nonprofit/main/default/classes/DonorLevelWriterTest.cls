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
}

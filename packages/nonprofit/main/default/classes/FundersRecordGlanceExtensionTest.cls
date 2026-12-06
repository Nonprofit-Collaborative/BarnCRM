/**
 * Grants at a Glance: a funder with an open application and a grant awarded this year shows
 * both and the next deadline; its funder contact sees the same; an account with no grants, or a
 * viewer without Grants, gets no card.
 */
@IsTest(testFor='ApexClass:FundersRecordGlanceExtension')
private class FundersRecordGlanceExtensionTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith(GrantTestData.ADMIN);
	}

	private static Map<String, Object> view(RecordGlance.Card card) {
		return card == null ? null : (Map<String, Object>) JSON.deserializeUntyped(JSON.serialize(card));
	}

	private static Object value(Map<String, Object> card, Integer index, String kind) {
		return ((Map<String, Object>) ((List<Object>) card.get('tiles'))[index]).get(kind);
	}

	@IsTest
	static void aFunderSeesOpenGrantsGrantedAndTheNextDeadline() {
		System.runAs(TestUsers.adminWith(GrantTestData.ADMIN)) {
			Account funder = GrantTestData.funder('Glance Foundation');
			Contact officer = TestDataFactory.person(new Contact(LastName = 'Zzglance Officer'));
			insert as user officer;
			Grant__c open = GrantTestData.grant('Open request', funder.Id, 'Applied');
			open.Application_Deadline__c = Date.today().addDays(14);
			open.Funder_Contact__c = officer.Id;
			Grant__c awarded = GrantTestData.grant('Awarded grant', funder.Id, 'Awarded');
			awarded.Amount_Awarded__c = 25000;
			insert as user new List<Grant__c>{ open, awarded };

			Test.startTest();
			Map<String, Object> card = view(new FundersRecordGlanceExtension().glance(funder.Id));
			Map<String, Object> contactCard = view(new FundersRecordGlanceExtension().glance(officer.Id));
			Test.stopTest();

			Assert.isNotNull(card, 'The funder gets the card');
			Assert.areEqual(BarnHelp.text('Funders', 'Funders_Glance_Title'), card.get('title'), 'The title');
			Assert.areEqual(1, (Decimal) value(card, 0, 'numberValue'), 'One open grant');
			Assert.areEqual(25000, (Decimal) value(card, 1, 'numberValue'), 'Granted this fiscal year');
			Assert.areEqual(
				String.valueOf(Date.today().addDays(14)),
				String.valueOf(value(card, 2, 'dateValue')),
				'The next deadline'
			);
			Assert.isNotNull(contactCard, 'The funder contact gets the card');
			Assert.areEqual(1, (Decimal) value(contactCard, 0, 'numberValue'), 'The grant they are the contact on');
		}
	}

	@IsTest
	static void noGrantsOrNoAccessGetsNoCard() {
		User reader = TestUsers.peopleReaderWith('GlanceFunReader', new List<String>{ 'BarnCRM_Read_Only' });
		Account funder;
		System.runAs(TestUsers.adminWith(GrantTestData.ADMIN)) {
			funder = GrantTestData.funder('Glance Quiet Trust');
			Assert.isNull(new FundersRecordGlanceExtension().glance(funder.Id), 'No grants, no card');
			insert as user GrantTestData.grant('Open request', funder.Id, 'Applied');
		}
		System.runAs(reader) {
			Assert.isNull(new FundersRecordGlanceExtension().glance(funder.Id), 'No Grants access, no card');
		}
	}
}

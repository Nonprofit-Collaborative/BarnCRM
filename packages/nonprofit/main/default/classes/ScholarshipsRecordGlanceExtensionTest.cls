/**
 * Scholarships at a Glance: a recipient with an accepted award sees it held with its amount; a
 * person with only a declined award, or a viewer without Scholarships, gets no card.
 */
@IsTest(testFor='ApexClass:ScholarshipsRecordGlanceExtension')
private class ScholarshipsRecordGlanceExtensionTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith(ScholarshipsTestData.ADMIN_SET);
	}

	private static Map<String, Object> view(RecordGlance.Card card) {
		return card == null ? null : (Map<String, Object>) JSON.deserializeUntyped(JSON.serialize(card));
	}

	@IsTest
	static void aRecipientSeesAwardsHeldAndAmounts() {
		System.runAs(ScholarshipsTestData.admin()) {
			Award_Cycle__c cycle = ScholarshipsTestData.cycle(null, null);
			Contact student = ScholarshipsTestData.person('Zzglancestudent');
			Award_Application__c application = ScholarshipsTestData.application(cycle.Id, student.Id, 'Awarded');
			ScholarshipsTestData.award(cycle.Id, application.Id, student.Id, 1500);

			Test.startTest();
			Map<String, Object> card = view(new ScholarshipsRecordGlanceExtension().glance(student.Id));
			Test.stopTest();

			Assert.isNotNull(card, 'The recipient gets the card');
			Assert.areEqual(BarnHelp.text('Scholarships', 'Scholarships_Glance_Title'), card.get('title'), 'The title');
			List<Object> tiles = (List<Object>) card.get('tiles');
			Assert.areEqual(1, (Decimal) ((Map<String, Object>) tiles[0]).get('numberValue'), 'One award held');
			Assert.areEqual(1500, (Decimal) ((Map<String, Object>) tiles[1]).get('numberValue'), 'Amount awarded');
		}
	}

	@IsTest
	static void aDeclinedAwardOrNoAccessGetsNoCard() {
		User reader = TestUsers.peopleReaderWith('GlanceSchReader', new List<String>{ 'BarnCRM_Read_Only' });
		Contact student;
		System.runAs(ScholarshipsTestData.admin()) {
			Award_Cycle__c cycle = ScholarshipsTestData.cycle(null, null);
			student = ScholarshipsTestData.person('Zzglancedeclined');
			Award_Application__c application = ScholarshipsTestData.application(cycle.Id, student.Id, 'Awarded');
			Award__c award = ScholarshipsTestData.award(cycle.Id, application.Id, student.Id, 1000);
			update as user new Award__c(Id = award.Id, Status__c = 'Declined');
			Assert.isNull(new ScholarshipsRecordGlanceExtension().glance(student.Id), 'Only a declined award, no card');
			update as user new Award__c(Id = award.Id, Status__c = 'Active');
		}
		System.runAs(reader) {
			Assert.isNull(
				new ScholarshipsRecordGlanceExtension().glance(student.Id),
				'No Scholarships access, no card'
			);
		}
	}
}

/**
 * The record page cards' feature switches in one call (perf review P-08): each key matches the
 * method the card asked before, for an administrator and for staff.
 */
@IsTest(testFor='ApexClass:RecordCardFeatures')
private class RecordCardFeaturesTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	@IsTest
	static void eachKeyMatchesItsCardsOwnSwitch() {
		System.runAs(TestUsers.admin()) {
			SettingsService.saveSystemValue('Features_Turned_On__c', FeatureSwitchService.RELATIONSHIPS);
			Map<String, Boolean> states = RecordCardFeatures.states();

			Assert.areEqual(4, states.size(), 'One key per card');
			Assert.areEqual(AddressMoveController.isFeatureOn(), states.get(RecordCardFeatures.ADDRESSES), 'Addresses');
			Assert.areEqual(
				AffiliationController.isFeatureOn(),
				states.get(RecordCardFeatures.AFFILIATIONS),
				'Affiliations'
			);
			Assert.isTrue(states.get(RecordCardFeatures.RELATIONSHIPS), 'Relationships is on');
			Assert.isFalse(states.get(RecordCardFeatures.AFFILIATIONS), 'Affiliations is off');
			Assert.areEqual(
				EngagementScoreController.isFeatureOn(),
				states.get(RecordCardFeatures.ENGAGEMENT_SCORE),
				'Engagement score'
			);
		}
	}

	@IsTest
	static void staffReadTheSameSwitches() {
		User staff;
		System.runAs(TestUsers.admin()) {
			SettingsService.saveSystemValue('Features_Turned_On__c', FeatureSwitchService.AFFILIATIONS);
			staff = TestDataFactory.createUser('Staff', new List<String>{ 'BarnCRM_Staff' });
		}
		Map<String, Boolean> states;
		Test.startTest();
		System.runAs(staff) {
			states = RecordCardFeatures.states();
		}
		Test.stopTest();

		Assert.isTrue(states.get(RecordCardFeatures.AFFILIATIONS), 'Staff see Affiliations on');
		Assert.isFalse(states.get(RecordCardFeatures.RELATIONSHIPS), 'And Relationships off');
	}
}

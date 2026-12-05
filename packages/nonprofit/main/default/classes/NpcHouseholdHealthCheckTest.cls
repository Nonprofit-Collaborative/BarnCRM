/**
 * The Nonprofit Cloud household drift report. No test org has Nonprofit Cloud, so the native
 * household group is stood in for by `groupedForTest`.
 */
@IsTest(testFor='ApexClass:NpcHouseholdHealthCheck')
private class NpcHouseholdHealthCheckTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	@IsTest
	static void driftShowsOnlyTheFirstFewNamesButCountsAll() {
		System.runAs(TestUsers.admin()) {
			List<Account> back = new List<Account>();
			for (Integer i = 0; i < 3; i++) {
				back.add(
					TestDataFactory.household(
						new Account(Name = 'Drift Back ' + i, Household_Model__c = HouseholdSelector.MODEL_CONVERTED)
					)
				);
			}
			Database.insert(back, AccessLevel.SYSTEM_MODE);
			NpcHouseholdHealthCheck.groupedForTest = new Set<Id>();

			NpcHouseholdHealthCheck.Drift drift = NpcHouseholdHealthCheck.drift(1);

			Assert.areEqual(3, drift.count, 'all three are counted');
			Assert.areEqual(1, drift.names.size(), 'only one name is shown');
		}
	}

	@IsTest
	static void driftListsWhereModelAndGroupDisagree() {
		System.runAs(TestUsers.admin()) {
			Account collision = HouseholdTestDataFactory.newHousehold('Drift Collision');
			Account settled = HouseholdTestDataFactory.newHousehold('Drift Settled');
			settled.Household_Model__c = HouseholdSelector.MODEL_CONVERTED;
			Account pinnedNoGroup = TestDataFactory.household(
				new Account(Name = 'Drift Pinned', Household_Model__c = HouseholdSelector.MODEL_NATIVE)
			);
			Account convertedBack = TestDataFactory.household(
				new Account(Name = 'Drift Converted Back', Household_Model__c = HouseholdSelector.MODEL_CONVERTED)
			);
			Account waiting = TestDataFactory.organization(new Account(Name = 'Drift Waiting'));
			Database.insert(
				new List<Account>{ collision, settled, pinnedNoGroup, convertedBack, waiting },
				AccessLevel.SYSTEM_MODE
			);
			NpcHouseholdHealthCheck.groupedForTest = new Set<Id>{ collision.Id, settled.Id, waiting.Id };

			Test.startTest();
			NpcHouseholdHealthCheck.Drift drift = NpcHouseholdHealthCheck.drift(10);
			List<HealthCheckService.Finding> findings = new GivingHealthCheckExtension().findings();
			Test.stopTest();

			Assert.areEqual(3, drift.count, 'collision, pinned without a group, converted back');
			Assert.isTrue(drift.names.contains('Drift Collision'), 'both models claim it');
			Assert.isTrue(drift.names.contains('Drift Pinned'), 'no native group');
			Assert.isTrue(drift.names.contains('Drift Converted Back'), 'not a household');
			Assert.isFalse(drift.names.contains('Drift Settled'), 'converted on purpose');
			Assert.isFalse(drift.names.contains('Drift Waiting'), 'native, not yet converted');
			Boolean reported = false;
			for (HealthCheckService.Finding finding : findings) {
				reported |= finding.getKey() == NpcHouseholdHealthCheck.HOUSEHOLD_DRIFT_KEY;
			}
			Assert.isTrue(reported, 'Health Check shows the drift report');
		}
	}
}

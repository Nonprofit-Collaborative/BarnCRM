/**
 * Org Optimizer's pass of the nightly Record Cleanup: a saved Field Utilization count past
 * its days is named for deletion and a recent one is kept.
 */
@IsTest(testFor='ApexClass:FieldUtilizationCleanup')
private class FieldUtilizationCleanupTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	@IsTest
	static void fieldUseCountsPastTheirDaysAreNamed() {
		System.runAs(TestUsers.admin()) {
			Field_Utilization_Snapshot__c old = new Field_Utilization_Snapshot__c(
				Object_Name__c = 'Account',
				Field_Name__c = 'Name',
				Taken_At__c = Datetime.now().addDays(-800)
			);
			Field_Utilization_Snapshot__c recent = new Field_Utilization_Snapshot__c(
				Object_Name__c = 'Account',
				Field_Name__c = 'Name',
				Taken_At__c = Datetime.now().addDays(-1)
			);
			insert as system new List<Field_Utilization_Snapshot__c>{ old, recent };

			Set<Id> named = new Set<Id>();
			Database.QueryLocatorIterator found = new FieldUtilizationCleanup().expiredRecords().iterator();
			while (found.hasNext()) {
				named.add(found.next().Id);
			}

			Assert.areEqual(730, FieldUtilizationCleanup.keepDays(), 'The shipped default');
			Assert.areEqual(new Set<Id>{ old.Id }, named, 'Only the count past 730 days is named');
		}
	}
}

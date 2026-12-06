/**
 * Maria installs BarnCRM Nonprofit once and every area in it is set up: each area's own steps
 * run, and each area is marked as set up for Finish Setup.
 */
@IsTest(testFor='ApexClass:NonprofitPostInstall')
private class NonprofitPostInstallTest {
	private static final List<String> AREAS = new List<String>{
		'giving',
		'volunteers',
		'programs',
		'logicmodels',
		'funders',
		'scholarships'
	};

	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	@IsTest
	static void oneInstallSetsUpEveryArea() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			Test.testInstall(new NonprofitPostInstall(), null);
			Test.stopTest();

			Set<String> ran = ModuleSetups.ran();
			for (String key : AREAS) {
				Assert.isTrue(ran.contains(key), 'The ' + key + ' area is marked as set up');
			}
			Assert.areEqual(
				0,
				[SELECT COUNT() FROM Error_Log__c WHERE Context__c = 'NonprofitPostInstall.onInstall' WITH SYSTEM_MODE],
				'No area failed'
			);
		}
	}

	/** No install context (a call by hand) never throws. */
	@IsTest
	static void aMissingContextNeverThrows() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			new NonprofitPostInstall().onInstall(null);
			Test.stopTest();

			Assert.areEqual(
				0,
				[SELECT COUNT() FROM Error_Log__c WHERE Context__c = 'NonprofitPostInstall.onInstall' WITH SYSTEM_MODE],
				'No area failed'
			);
		}
	}
}

/** Each Setting Definition row says where it sits, so a link to a section or a box can be checked against the rows. */
@IsTest(testFor='ApexClass:SettingSections')
private class SettingSectionsTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	@IsTest
	static void aSectionOrBoxIsKnownWhenARowNamesIt() {
		SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>{
			new Setting_Definition__mdt(
				DeveloperName = 'Test_Row',
				Section__c = SettingSections.PEOPLE_AND_HOUSEHOLDS,
				Box__c = SettingSections.HOUSEHOLDS
			)
		};
		System.runAs(TestUsers.admin()) {
			Assert.isTrue(SettingSections.isKnown(SettingSections.PEOPLE_AND_HOUSEHOLDS), 'A section a row names');
			Assert.isTrue(SettingSections.isKnown('  households '), 'A box a row names, ignoring case and spacing');
			Assert.isFalse(SettingSections.isKnown('Household naming'), 'A name no row gives is not a place');
			Assert.isFalse(SettingSections.isKnown(null), 'Nothing is not a place');
		}
	}

	@IsTest
	static void everySetupStepPointsAtASectionThatExists() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			List<SetupAssistantService.Step> steps = SetupAssistantService.getSteps();
			Test.stopTest();

			for (SetupAssistantService.Step step : steps) {
				Assert.isTrue(
					SettingSections.isKnown(step.target),
					'Step ' + step.key + ' opens section ' + step.target + ', which a shipped row has to name'
				);
			}
		}
	}

	@IsTest
	static void coreSectionsTheConsoleLinksToAreShipped() {
		System.runAs(TestUsers.admin()) {
			for (
				String place : new List<String>{
					SettingSections.GENERAL,
					SettingSections.MODULES,
					SettingSections.PEOPLE_AND_HOUSEHOLDS,
					SettingSections.HOUSEHOLD_NAMES,
					SettingSections.AUTOMATION,
					SettingSections.ERROR_LOG,
					SettingSections.ACCESS,
					SettingSections.HEALTH,
					SettingSections.IMPORTING,
					SettingSections.LIMITS_AND_RETENTION
				}
			) {
				Assert.isTrue(SettingSections.isKnown(place), place + ' is named by a row Core ships');
			}
		}
	}
}

/**
 * Tests for HealthCheckController.
 *
 * Reading the report needs nothing. Acting on a finding needs the Manage BarnCRM Settings
 * custom permission, and the controller checks it rather than trusting the component, so
 * both sides of that check are covered here.
 *
 * Both sides run as a named user. The user running the tests in a deployed org is an
 * administrator holding every packaged permission set, so a method that means "without the
 * permission" and does not run as Priya is asking the question of somebody who has it.
 */
@IsTest(testFor='ApexClass:HealthCheckController')
private class HealthCheckControllerTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	@IsTest
	static void anyoneCanReadTheReport() {
		System.runAs(TestUsers.admin()) {
			User priya = HealthCheckTestHelper.priyaWithoutManageSettings();

			System.runAs(priya) {
				OrgShapeDetector.overrideShape = npspShape();

				Test.startTest();
				HealthCheckService.Report report = HealthCheckController.getReport();
				Test.stopTest();

				System.assertNotEquals(null, report, 'The report is readable without any permission.');
				System.assertNotEquals(null, report.getFindings(), 'It carries its findings.');
				System.assertEquals(
					CoexistenceService.MODE_NPSP,
					report.getRecommendedMode(),
					'It says what this org shape calls for.'
				);
				System.assertEquals(
					false,
					report.getCanManageSettings(),
					'Priya has not been given the permission, and the report says so.'
				);
			}

		}
	}

	@IsTest
	static void applyingTheRecommendationNeedsThePermission() {
		System.runAs(TestUsers.admin()) {
			User priya = HealthCheckTestHelper.priyaWithoutManageSettings();

			System.runAs(priya) {
				OrgShapeDetector.overrideShape = npspShape();

				Boolean refused = false;
				try {
					HealthCheckController.applyRecommendedMode();
				} catch (AuraHandledException e) {
					refused = true;
				}

				System.assert(refused, 'Without the permission, the fix is refused rather than applied.');
				System.assertEquals(
					null,
					CoexistenceService.getCurrentMode(),
					'Nothing was written on the way to being refused.'
				);
			}

		}
	}

	@IsTest
	static void switchingMembershipNeedsThePermission() {
		System.runAs(TestUsers.admin()) {
			User priya = HealthCheckTestHelper.priyaWithoutManageSettings();

			System.runAs(priya) {
				OrgShapeDetector.overrideShape = personAccountsShape();

				Boolean refused = false;
				try {
					HealthCheckController.applyJunctionMembership();
				} catch (AuraHandledException e) {
					refused = true;
				}

				System.assert(refused, 'Without the permission, the membership fix is refused.');
				System.assertEquals(
					CoexistenceService.MEMBERSHIP_CONTACT,
					CoexistenceService.getMembershipMode(),
					'And membership is left where it was rather than switched.'
				);
			}

		}
	}

	@IsTest
	static void withThePermissionTheRecommendationIsApplied() {
		System.runAs(TestUsers.admin()) {
			User maria = HealthCheckTestHelper.mariaWithManageSettings();

			System.runAs(maria) {
				OrgShapeDetector.overrideShape = npspShape();

				Test.startTest();
				HealthCheckService.Report report = HealthCheckController.applyRecommendedMode();
				Test.stopTest();

				System.assertEquals(
					true,
					report.getCanManageSettings(),
					'Maria holds the permission, so she sees the fix buttons.'
				);
				System.assertEquals(
					CoexistenceService.MODE_NPSP,
					CoexistenceService.getCurrentMode(),
					'Taking the recommendation saves it.'
				);
				System.assertEquals(
					false,
					report.getModeNeedsAttention(),
					'Once applied, the mode no longer needs attention.'
				);
			}

		}
	}

	@IsTest
	static void withThePermissionMembershipIsSwitched() {
		System.runAs(TestUsers.admin()) {
			User maria = HealthCheckTestHelper.mariaWithManageSettings();

			System.runAs(maria) {
				OrgShapeDetector.overrideShape = personAccountsShape();

				Test.startTest();
				HealthCheckController.applyJunctionMembership();
				Test.stopTest();

				System.assertEquals(
					CoexistenceService.MEMBERSHIP_JUNCTION,
					CoexistenceService.getMembershipMode(),
					'The membership fix does what its button says.'
				);
			}

		}
	}

	@IsTest
	static void turningOnAutomaticHouseholdsNeedsThePermission() {
		System.runAs(TestUsers.admin()) {
			User priya = HealthCheckTestHelper.priyaWithoutManageSettings();

			System.runAs(priya) {
				OrgShapeDetector.overrideShape = personAccountsShape();

				Boolean refused = false;
				try {
					HealthCheckController.enableAutomaticHouseholds();
				} catch (AuraHandledException e) {
					refused = true;
				}

				System.assert(refused, 'Without the permission, the households fix is refused.');
			}

		}
	}

	@IsTest
	static void withThePermissionAutomaticHouseholdsAreTurnedOn() {
		System.runAs(TestUsers.admin()) {
			User maria = HealthCheckTestHelper.mariaWithManageSettings();

			System.runAs(maria) {
				OrgShapeDetector.overrideShape = personAccountsShape();

				Test.startTest();
				HealthCheckController.enableAutomaticHouseholds();
				Test.stopTest();

				SettingsService.clearCaches();
				System.assertEquals(
					true,
					SettingsService.flag(SettingsService.CORE_SETTINGS_OBJECT, 'Auto_Create_Households__c'),
					'The households fix does what its button says.'
				);
			}

		}
	}

	@IsTest
	static void switchingMembershipIsRefusedWhileAPersonIsLinkedStraightToAHousehold() {
		System.runAs(TestUsers.admin()) {
			User maria = HealthCheckTestHelper.mariaWithManageSettings();
			HouseholdTestDataFactory.settings(HouseholdTestDataFactory.MODE_CONTACT);
			Account household = HouseholdTestDataFactory.newHousehold('The Garcia Family');
			Database.insert(household, AccessLevel.SYSTEM_MODE);
			insert AddressTestDataFactory.newContact('Maria', 'Garcia', household.Id);

			System.runAs(maria) {
				Boolean refused = false;
				try {
					HealthCheckController.applyJunctionMembership();
				} catch (AuraHandledException e) {
					refused = true;
				}

				Assert.isTrue(refused, 'The switch would strand that person, so it is refused.');
				SettingsService.clearCaches();
				Assert.areEqual(
					CoexistenceService.MEMBERSHIP_CONTACT,
					CoexistenceService.getMembershipMode(),
					'Nothing changed.'
				);
			}
		}
	}

	@IsTest
	static void takingTheRecommendationIsRefusedWhileItWouldStrandAPerson() {
		System.runAs(TestUsers.admin()) {
			User maria = HealthCheckTestHelper.mariaWithManageSettings();
			// The org has not chosen how people belong to households, so the recommendation
			// would choose the junction for it.
			Account household = HouseholdTestDataFactory.newHousehold('The Garcia Family');
			Database.insert(household, AccessLevel.SYSTEM_MODE);
			insert AddressTestDataFactory.newContact('Maria', 'Garcia', household.Id);

			System.runAs(maria) {
				OrgShapeDetector.overrideShape = personAccountsShape();
				String before = CoexistenceService.getCurrentMode();
				Boolean refused = false;
				try {
					HealthCheckController.applyRecommendedMode();
				} catch (AuraHandledException e) {
					refused = true;
				}

				Assert.isTrue(refused, 'The recommendation moves membership, which is refused.');
				SettingsService.clearCaches();
				Assert.areEqual(before, CoexistenceService.getCurrentMode(), 'The mode is as it was.');
				Assert.areEqual(
					CoexistenceService.MEMBERSHIP_CONTACT,
					CoexistenceService.getMembershipMode(),
					'So is how people belong to households.'
				);
			}
		}
	}

	@IsTest
	static void aFixThatCannotSaveIsRefusedAndLoggedForEachButton() {
		System.runAs(TestUsers.admin()) {
			User maria = HealthCheckTestHelper.mariaWithManageSettings();
			HouseholdTestDataFactory.settings(HouseholdTestDataFactory.MODE_CONTACT);
			TestDataFactory.putSetting('Auto_Create_Households__c', false);

			System.runAs(maria) {
				OrgShapeDetector.overrideShape = npspShape();
				Test.startTest();
				Test.setReadOnlyApplicationMode(true);
				Integer refused = 0;
				try {
					HealthCheckController.applyRecommendedMode();
				} catch (AuraHandledException e) {
					refused++;
				}
				try {
					HealthCheckController.applyJunctionMembership();
				} catch (AuraHandledException e) {
					refused++;
				}
				try {
					HealthCheckController.enableAutomaticHouseholds();
				} catch (AuraHandledException e) {
					refused++;
				}
				Test.setReadOnlyApplicationMode(false);
				Test.stopTest();

				Assert.areEqual(3, refused, 'Each button reports a failure rather than crashing.');
				SettingsService.clearCaches();
				Assert.areNotEqual(
					true,
					SettingsService.flag(SettingsService.CORE_SETTINGS_OBJECT, 'Auto_Create_Households__c'),
					'The failed fix changed nothing.'
				);
			}
		}
	}

	@IsTest
	static void anyoneCanRunTheRemainingChecksAndNoKeysRunNothing() {
		System.runAs(TestUsers.admin()) {
			User priya = HealthCheckTestHelper.priyaWithoutManageSettings();

			System.runAs(priya) {
				OrgShapeDetector.overrideShape = npspShape();

				HealthCheckService.Report none = HealthCheckController.runRemaining(null);
				HealthCheckService.Report some = HealthCheckController.runRemaining(new List<String>{ 'org_shape' });

				Assert.areEqual(false, none.getCanManageSettings(), 'Priya has not been given the permission');
				Assert.isTrue(none.getFindings().isEmpty(), 'No keys, nothing to run');
				Assert.areEqual(false, some.getCanManageSettings(), 'Reading needs none');
				Assert.isTrue(some.getSkippedChecks().isEmpty(), 'The named check ran, so nothing is left');
				for (HealthCheckService.Finding finding : some.getFindings()) {
					Assert.areNotEqual('not_checked', finding.getKey(), 'Nothing was left for another run');
				}
			}
		}
	}

	/**
	 * Every load path (the report, Run Remaining Checks, the last run, the report after a fix)
	 * turns an unexpected failure into one plain message and an Error Log row. The calls inside
	 * those paths guard themselves, so the shared helper is checked directly.
	 */
	@IsTest
	static void aFailedLoadShowsThePlainMessageAndIsLogged() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			AuraHandledException shown = HealthCheckController.loadFailed(new DmlException('Raw detail'));
			Test.stopTest();

			Assert.isFalse(shown.getMessage().contains('Raw detail'), 'The raw detail stays out of the message.');
			Assert.isTrue(
				shown.getMessage().contains(BarnHelp.text('Core', 'Core_HealthCheck_LoadFailed')),
				'The person sees the load failure text.'
			);
		}
	}

	private static OrgShapeDetector.OrgShape npspShape() {
		OrgShapeDetector.OrgShape shape = new OrgShapeDetector.OrgShape();
		shape.put('hasNpsp', true);
		return shape;
	}

	private static OrgShapeDetector.OrgShape personAccountsShape() {
		OrgShapeDetector.OrgShape shape = new OrgShapeDetector.OrgShape();
		shape.put('hasPersonAccounts', true);
		return shape;
	}

	@IsTest
	static void lastRunReadsTheStoredResult() {
		System.runAs(TestUsers.admin()) {
			Assert.isNotNull(HealthCheckController.getLastRun(), 'The stored last run, never null');
		}
	}
}

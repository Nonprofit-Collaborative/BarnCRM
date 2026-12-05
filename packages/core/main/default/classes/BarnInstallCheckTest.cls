/**
 * The install and upgrade test's global entry points: each delegates to the public
 * service and runs only for someone who may run setup. Maria may manage settings; Priya may
 * not and has no Customize Application; Ada has Customize Application only, which is enough
 * while nobody in the org holds Manage BarnCRM Settings (the bootstrap).
 */
@IsTest(testFor='ApexClass:BarnInstallCheck, ApexClass:BarnCRMPermissions')
private class BarnInstallCheckTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	private class StubSetup implements ModuleSetup {
		public Integer timesRun = 0;

		public void runSetup(Id installerId) {
			timesRun++;
		}
	}

	private static StubSetup stubbedGiving() {
		StubSetup stub = new StubSetup();
		ModuleSetups.noneForTest = true;
		ModuleSetups.overrides.put('Giving', stub);
		ModuleDetectionService.givingPresentOverride = true;
		return stub;
	}

	@IsTest
	static void healthCheckReturnsAPlainSummary() {
		System.runAs(TestUsers.admin()) {
			User maria = HealthCheckTestHelper.mariaWithManageSettings();
			System.runAs(maria) {
				// Null where the Org Optimizer module, which holds Health Check, is not installed.
				List<HealthCheckService.Finding> direct = HealthCheckService.runInstalled();
				Integer expected = direct == null ? 0 : direct.size();

				// Its own limits: a second run in the same budget would leave checks for later.
				Test.startTest();
				Map<String, Object> summary = BarnInstallCheck.runHealthCheck();
				Test.stopTest();

				Assert.areEqual(direct != null, summary.get('available'), 'Says whether Health Check ran');
				Assert.areEqual(expected, summary.get('findings'), 'Every finding counted');
				List<String> errors = (List<String>) summary.get('errorFindings');
				Assert.areEqual(errors.size(), summary.get('errors'), 'One line per error');
			}
		}
	}

	@IsTest
	static void finishSetupRunsThePackagesStepsAndMarksIt() {
		System.runAs(TestUsers.admin()) {
			User maria = HealthCheckTestHelper.mariaWithManageSettings();
			StubSetup giving = stubbedGiving();
			System.runAs(maria) {
				List<String> done = BarnInstallCheck.finishSetup('Giving');

				Assert.areEqual(1, giving.timesRun, 'Giving setup ran');
				Assert.areEqual(1, done.size(), 'Named once');
				Assert.isTrue(ModuleSetups.ran().contains('giving'), 'Marked');
			}
		}
	}

	@IsTest
	static void everyEntryPointNeedsSetupAccess() {
		System.runAs(TestUsers.admin()) {
			// The standard profile: one on the running admin's profile has Customize Application.
			User priya = TestUsers.standardUser('Priya');
			StubSetup giving = stubbedGiving();
			BarnCRMPermissions.anyoneManagesOverride = false;
			Integer refused = 0;
			System.runAs(priya) {
				try {
					BarnInstallCheck.runHealthCheck();
				} catch (ModuleManagerService.ModuleManagerException expected) {
					refused++;
				}
				try {
					BarnInstallCheck.loadSampleData();
				} catch (ModuleManagerService.ModuleManagerException expected) {
					refused++;
				}
				try {
					BarnInstallCheck.finishSetup('Giving');
				} catch (ModuleManagerService.ModuleManagerException expected) {
					refused++;
				}
			}
			Assert.areEqual(3, refused, 'No Customize Application, so no bootstrap either');
			Assert.areEqual(0, giving.timesRun, 'Nothing ran');
		}
	}

	@IsTest
	static void customizeApplicationRunsSetupOnlyWhileNobodyManagesSettings() {
		// On the test profile, with Customize Application from a test-made set: an admin profile
		// in an org that installed BarnCRM for admins holds every BarnCRM permission.
		User ada = TestUsers.grantAccess(
			TestUsers.minimumAccessUserWith('Ada', new List<String>()),
			new List<String>{ 'user:CustomizeApplication', 'user:ViewSetup' }
		);
		System.runAs(ada) {
			Assert.isFalse(BarnCRMPermissions.canManageSettings(), 'Ada holds no BarnCRM set');

			BarnCRMPermissions.anyoneManagesOverride = true;
			Assert.isFalse(BarnCRMPermissions.canRunSetup(), 'Someone can do it, so not Ada');

			BarnCRMPermissions.anyoneManagesOverride = false;
			Assert.isTrue(BarnCRMPermissions.canRunSetup(), 'Nobody can, so an admin may start');
		}
	}
}

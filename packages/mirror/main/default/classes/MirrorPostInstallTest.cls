/**
 * Installing Mirror adds it to Core's setup marker, so Health Check and the Modules page do not
 * flag it for Finish Setup.
 */
@IsTest(testFor='ApexClass:MirrorPostInstall')
private class MirrorPostInstallTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	@IsTest
	static void installingMirrorMarksItsSetup() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			Test.testInstall(new MirrorPostInstall(), null);
			Test.stopTest();

			Assert.isTrue(ModuleSetups.ran().contains('mirror'), 'Setup recorded for Mirror.');
		}
	}

	@IsTest
	static void finishSetupRunsTheSameStepTwiceSafely() {
		System.runAs(TestUsers.admin()) {
			MirrorPostInstall setup = new MirrorPostInstall();
			setup.runSetup(null);
			setup.runSetup(null);

			Assert.isTrue(ModuleSetups.ran().contains('mirror'), 'Still recorded once.');
		}
	}
}

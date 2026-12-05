/**
 * The Org Optimizer page's badge reads: Core's Error Log tile and the stored last Health Check
 * run, through the package's own controller.
 */
@IsTest(testFor='ApexClass:OrgOptimizerPageController')
private class OrgOptimizerPageControllerTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	@IsTest
	static void theErrorLogTileIsCoresTile() {
		System.runAs(TestUsers.admin()) {
			Assert.isNotNull(OrgOptimizerPageController.getErrorLogTile(5), 'The tile, read by Core');
		}
	}

	@IsTest
	static void aNeverRunHealthCheckHasNoDate() {
		System.runAs(TestUsers.admin()) {
			Map<String, Object> summary = (Map<String, Object>) JSON.deserializeUntyped(
				JSON.serialize(OrgOptimizerPageController.getLastRun())
			);
			Assert.isNull(summary.get('ranAt'), 'Not run yet');
		}
	}

	/** Staff open the page too: the Health Check badge reads for them. */
	@IsTest
	static void staffReadTheLastRun() {
		User staff = TestUsers.standardUserWith('Zzopt Staff', new List<String>{ 'BarnCRM_Staff' });
		System.runAs(staff) {
			Assert.isNotNull(OrgOptimizerPageController.getLastRun(), 'The badge reads for staff');
		}
	}
}

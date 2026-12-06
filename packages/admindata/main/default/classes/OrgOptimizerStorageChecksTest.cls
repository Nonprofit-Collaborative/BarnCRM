/**
 * OrgOptimizerStorageChecks: the storage finding reads the org's limits and is as serious as the
 * most used one; the BarnCRM storage finding counts BarnCRM's own objects, capped.
 */
@IsTest(testFor='ApexClass:OrgOptimizerStorageChecks')
private class OrgOptimizerStorageChecksTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	@IsTest
	static void theLimitsFindingNamesEachLimitAndTakesTheHighestUse() {
		System.runAs(TestUsers.admin()) {
			OrgLimitReader.useLimitsForTest(
				new Map<String, List<Integer>>{
					'DataStorageMB' => new List<Integer>{ 150, 200 },
					'FileStorageMB' => new List<Integer>{ 10, 0 }
				}
			);

			Test.startTest();
			HealthCheckService.Finding finding = OrgOptimizerStorageChecks.limitsFinding();
			Test.stopTest();

			Assert.areEqual('org_optimizer_storage_limits', finding.getKey(), 'The storage finding.');
			Assert.areEqual(HealthCheckService.SEVERITY_INFO, finding.getSeverity(), '75% is below the warning.');
			Assert.isTrue(
				finding.getDetail().contains(Label.Core_OrgOptimizer_LimitDataStorage),
				'Names data storage.'
			);
			Assert.isTrue(finding.getDetail().contains('(75%)'), 'Used over allowed, as a percentage.');
			Assert.isTrue(finding.getDetail().contains('(0%)'), 'A limit of zero reads as 0%, not an error.');
		}
	}

	@IsTest
	static void aLimitNearlyUsedIsAWarningThenAnError() {
		System.runAs(TestUsers.admin()) {
			OrgLimitReader.useLimitsForTest(
				new Map<String, List<Integer>>{ 'DataStorageMB' => new List<Integer>{ 170, 200 } }
			);
			Assert.areEqual(
				HealthCheckService.SEVERITY_WARNING,
				OrgOptimizerStorageChecks.limitsFinding().getSeverity(),
				'85% is a warning.'
			);
			OrgLimitReader.useLimitsForTest(
				new Map<String, List<Integer>>{ 'SingleEmail' => new List<Integer>{ 196, 200 } }
			);
			Assert.areEqual(
				HealthCheckService.SEVERITY_ERROR,
				OrgOptimizerStorageChecks.limitsFinding().getSeverity(),
				'98% of any limit is an error.'
			);
			OrgLimitReader.useLimitsForTest(new Map<String, List<Integer>>());
			Assert.isNull(OrgOptimizerStorageChecks.limitsFinding(), 'No limit reported, nothing said.');
		}
	}

	@IsTest
	static void readsTheRealLimitsWithoutAnOverride() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			HealthCheckService.Finding finding = OrgOptimizerStorageChecks.limitsFinding();
			Test.stopTest();

			Assert.isTrue(finding == null || String.isNotBlank(finding.getDetail()), 'Each limit read is named.');
		}
	}

	@IsTest
	static void countsBarnCrmOwnObjects() {
		System.runAs(TestUsers.admin()) {
			List<Error_Log__c> entries = new List<Error_Log__c>();
			for (Integer index = 0; index < 200; index++) {
				entries.add(new Error_Log__c(Message__c = 'Entry ' + index, Status__c = 'New'));
			}
			insert entries;

			Test.startTest();
			List<OrgOptimizerStorageChecks.OwnObject> owned = OrgOptimizerStorageChecks.ownObjects();
			HealthCheckService.Finding finding = OrgOptimizerStorageChecks.ownObjectsFinding();
			Test.stopTest();

			OrgOptimizerStorageChecks.OwnObject errorLog;
			for (OrgOptimizerStorageChecks.OwnObject own : owned) {
				if (own.apiName.endsWith('Error_Log__c')) {
					errorLog = own;
				}
			}
			Assert.isNotNull(errorLog, 'The Error Log is one of BarnCRM\'s own objects.');
			Assert.areEqual(200, errorLog.records, 'Every entry is counted.');
			Assert.isFalse(errorLog.moreThan, 'Under the cap.');
			Assert.areEqual(0.4, errorLog.estimatedMB, 'At 2 KB a record.');
			Assert.areEqual(HealthCheckService.SEVERITY_INFO, finding.getSeverity(), 'Information only.');
			Assert.isTrue(finding.getDetail().contains(errorLog.label), 'The finding names each object.');
			Assert.areEqual(
				ArchiveViewerService.allowed(),
				finding.getFixTarget() != null,
				'View Archived Records only for someone who may open them.'
			);
		}
	}
}

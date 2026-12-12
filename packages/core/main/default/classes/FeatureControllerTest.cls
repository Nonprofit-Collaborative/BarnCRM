/**
 * Getting Started lists every Core switch with its name, description and state; a tool page
 * asks whether its tool is on.
 */
@IsTest(testFor='ApexClass:FeatureController')
private class FeatureControllerTest {
	@TestSetup
	static void createTestUsers() {
		System.runAs(TestUsers.admin()) {
			TestUsers.standardUserWith('Okonkwo', new List<String>{ 'BarnCRM_Staff' });
		}
	}

	@IsTest
	static void staffReadWhetherAToolIsOn() {
		User staff = [
			SELECT Id
			FROM User
			WHERE LastName = 'Okonkwo'
			WITH SYSTEM_MODE
			ORDER BY CreatedDate DESC
			LIMIT 1
		];
		Boolean expected;
		System.runAs(TestUsers.admin()) {
			expected = FeatureSwitchService.isOn(FeatureSwitchService.DUPLICATE_REVIEW);
		}
		Boolean shown;
		System.runAs(staff) {
			Test.startTest();
			shown = FeatureController.isOn(FeatureSwitchService.DUPLICATE_REVIEW);
			Test.stopTest();
		}

		Assert.areEqual(expected, shown, 'A Staff holder reads the same answer as an admin');
	}

	@IsTest
	static void listsEverySwitchWithItsNameAndState() {
		System.runAs(TestUsers.admin()) {
			TestSettings.newInstall();

			Test.startTest();
			List<FeatureController.FeatureRow> rows = FeatureController.rows();
			Test.stopTest();

			Assert.areEqual(10, rows.size(), 'Five tools and five groups');
			Map<String, String> labelNames = new Map<String, String>{
				'DataManager' => System.Label.Core_DataManager_Title,
				'DuplicateReview' => System.Label.Core_DuplicateMatching_Title,
				'GovernanceHub' => System.Label.Core_Feature_GovernanceHub_Name,
				'RollupBuilder' => System.Label.Core_SettingsGroup_RollupBuilder,
				'Payments' => System.Label.Core_Feature_Payments_Name,
				'HouseholdUpkeep' => System.Label.Core_SettingsGroup_Households,
				'Addresses' => System.Label.Core_Feature_Addresses_Name,
				'Relationships' => System.Label.Core_Feature_Relationships_Name,
				'Affiliations' => System.Label.Core_Feature_Affiliations_Name,
				'PreferredEmail' => System.Label.Core_Feature_PreferredEmail_Name
			};
			for (FeatureController.FeatureRow row : rows) {
				Assert.isTrue(labelNames.containsKey(row.key), 'A known switch: ' + row.key);
				Assert.areEqual(labelNames.get(row.key), row.name, 'Its label name: ' + row.key);
				Assert.isNotNull(row.description, 'And a description: ' + row.key);
				Assert.isFalse(row.isOn, 'Every switch is off here (TestSettings.newInstall)');
			}
		}
	}

	@IsTest
	static void aToolPageReadsWhetherItsToolIsOn() {
		System.runAs(TestUsers.admin()) {
			TestSettings.newInstall();
			Boolean before = FeatureController.isOn(FeatureSwitchService.DATA_MANAGER);

			Test.startTest();
			FeatureSwitchService.turnOn(FeatureSwitchService.DATA_MANAGER);
			Boolean after = FeatureController.isOn(FeatureSwitchService.DATA_MANAGER);
			Test.stopTest();

			Assert.isFalse(before, 'Data Manager starts off');
			Assert.isTrue(after, 'And reads on once turned on');
			Assert.isFalse(FeatureController.isOn('Rollups'), 'A key that is not a switch reads off');
			Assert.areEqual(
				System.Label.Core_DataManager_Title,
				FeatureController.nameOf(FeatureSwitchService.DATA_MANAGER),
				'A switch is named by its label'
			);
		}
	}
}

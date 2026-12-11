/**
 * Tests for the Fundraising Settings page's sections: each shows to the people its tool lets in,
 * and each connection only where it applies.
 */
@IsTest(testFor='ApexClass:FundraisingSettingsController')
private class FundraisingSettingsControllerTest {
	@IsTest
	static void anAdministratorOpensEverySetupSection() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Test.startTest();
			List<String> sections = FundraisingSettingsController.sections();
			Test.stopTest();

			Assert.isTrue(sections.size() >= 4, 'An administrator sees at least the four setup sections.');
			Assert.areEqual(
				new List<String>{
					FundraisingSettingsController.RECEIPTS,
					FundraisingSettingsController.DONOR_LEVELS,
					FundraisingSettingsController.STEWARDSHIP,
					FundraisingSettingsController.ACCOUNTING_PERIODS
				},
				new List<String>{ sections[0], sections[1], sections[2], sections[3] },
				'The four setup sections come first, in page order.'
			);
		}
	}

	@IsTest
	static void staffSeeOnlyTheReceiptLetters() {
		System.runAs(TestDataFactory.createUser('Staff', new List<String>{ 'BarnCRM_Staff', 'Fundraising_Staff' })) {
			List<String> sections = FundraisingSettingsController.available();

			Assert.areEqual(
				new List<String>{ FundraisingSettingsController.RECEIPTS },
				sections,
				'The org-wide setup sections need Manage BarnCRM Settings; receipts show to anyone who reads them.'
			);
		}
	}

	@IsTest
	static void eachConnectionShowsOnlyWhereItApplies() {
		User syncer = TestDataFactory.createUser(
			'Syncer',
			new List<String>{
				'BarnCRM_Read_Only',
				'Fundraising_Read_Only',
				'Salesforce_Records_Sync',
				'Accounting_Export'
			}
		);
		System.runAs(syncer) {
			Set<String> sections = new Set<String>(FundraisingSettingsController.available());

			Assert.isTrue(
				sections.contains(FundraisingSettingsController.ACCOUNTING_EXPORT),
				'Accounting Export applies in every org.'
			);
			Assert.areEqual(
				OpportunityMirrorService.isAvailable(),
				sections.contains(FundraisingSettingsController.OPPORTUNITY_SYNC),
				'The gift record sync shows only where its Salesforce object exists.'
			);
			Assert.areEqual(
				CampaignSyncService.isAvailable(),
				sections.contains(FundraisingSettingsController.CAMPAIGN_SYNC),
				'The appeal sync shows only where its Salesforce object exists.'
			);
			Assert.areEqual(
				GiftTransactionMirrorService.isAvailable(),
				sections.contains(FundraisingSettingsController.GIFT_TRANSACTION_SYNC),
				'Gift Transaction Sync shows only in an org with the Nonprofit Cloud gift objects.'
			);
			Assert.isFalse(
				sections.contains(FundraisingSettingsController.DONOR_LEVELS),
				'Syncing records gives no org-wide setup section.'
			);
		}
	}
}

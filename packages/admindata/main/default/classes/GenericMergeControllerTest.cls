/**
 * The Merge Records area: the view lists only merges of BarnCRM objects, undo works on
 * one merge, and someone without Manage BarnCRM Settings is refused.
 */
@IsTest(testFor='ApexClass:GenericMergeController, ApexClass:AutoMergeController')
private class GenericMergeControllerTest {
	@TestSetup
	static void createTestUsers() {
		TestUsers.admin();
		TestUsers.withPermissionSets(new List<String>{ 'BarnCRM_Staff' });
	}

	private static Import_Template__c mapping(String name) {
		Import_Template__c template = ImportTestDataFactory.template(
			ImportTestDataFactory.donorMapping(),
			ImportTemplateService.RULE_EMAIL
		);
		template.Name = name;
		update template;
		return template;
	}

	@IsTest
	static void listsAndUndoesOneMerge() {
		System.runAs(TestUsers.admin()) {
			TestDataFactory.putSetting('Generic_Merge_Enabled__c', true);
			Import_Template__c keep = mapping('Gifts 2025');
			Import_Template__c other = mapping('Gifts 2025 copy');
			String objectName = Import_Template__c.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getName();
			GenericMergeController.mergeRecords(objectName, keep.Id, other.Id, new List<String>());

			Test.startTest();
			GenericMergeController.PanelView view = GenericMergeController.getView();
			Assert.isTrue(view.enabled, 'Merge Records is on');
			Assert.areEqual(1, view.merges.size(), 'The merge is listed');
			Assert.isTrue(view.merges[0].canUndo, 'And can be undone');
			Assert.areEqual(0, AutoMergeController.getView().runs.size(), 'Auto-merge lists only people merges');
			view = GenericMergeController.undo(view.merges[0].journalId);
			Test.stopTest();

			Assert.areEqual(AutoMergeService.UNDONE, view.merges[0].status, 'Undone');
			Assert.isFalse(view.merges[0].canUndo, 'Nothing left to undo');
		}
	}

	@IsTest
	static void refusesSomeoneWhoCannotManageSettings() {
		User staff = TestUsers.withPermissionSets(new List<String>{ 'BarnCRM_Staff' });
		System.runAs(staff) {
			Test.startTest();
			try {
				GenericMergeController.getView();
				Assert.fail('Merge Records needs Manage BarnCRM Settings');
			} catch (AuraHandledException expected) {
				Assert.isTrue(String.isNotBlank(expected.getMessage()), 'Told why');
			}
			Test.stopTest();
		}
	}

	@IsTest
	static void staffNeitherMergeNorUndo() {
		String objectName = Import_Template__c.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getName();
		Import_Template__c keep;
		Import_Template__c other;
		Id journalId;
		System.runAs(TestUsers.admin()) {
			TestDataFactory.putSetting('Generic_Merge_Enabled__c', true);
			keep = mapping('Gifts 2025');
			other = mapping('Gifts 2025 copy');
			Import_Template__c merged = mapping('Gifts 2025 old');
			GenericMergeController.mergeRecords(objectName, keep.Id, merged.Id, new List<String>());
			journalId = GenericMergeController.getView().merges[0].journalId;
		}
		User staff = TestUsers.standardUserWith('MergeStaff', new List<String>{ 'BarnCRM_Staff' });
		List<String> messages = new List<String>();

		Test.startTest();
		System.runAs(staff) {
			try {
				GenericMergeController.mergeRecords(objectName, keep.Id, other.Id, new List<String>());
			} catch (AuraHandledException refused) {
				messages.add(refused.getMessage());
			}
			try {
				GenericMergeController.undo(journalId);
			} catch (AuraHandledException refused) {
				messages.add(refused.getMessage());
			}
		}
		Test.stopTest();

		String refusal = BarnHelp.text('Core', 'Core_Duplicates_ErrorPermissionRequired');
		Assert.areEqual(new List<String>{ refusal, refusal }, messages, 'Both are refused in words');
		System.runAs(TestUsers.admin()) {
			Assert.areEqual(
				2,
				[SELECT COUNT() FROM Import_Template__c WHERE Name LIKE 'Gifts 2025%' WITH USER_MODE],
				'Both records stay, and the merged one is not brought back'
			);
		}
	}
}

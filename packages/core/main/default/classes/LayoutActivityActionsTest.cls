/**
 * The standard activity actions added after install: Health Check names the BarnCRM
 * layouts that lack any of them, its fix adds only what is missing in one queued deployment,
 * a refusal or failure is written to the Error Log, and only someone who may manage settings
 * can press it. The Metadata API cannot run in a test, so the layouts are the in-memory
 * gateway's and the module's Setting Module row is a stand-in naming made-up objects.
 */
@IsTest(testFor='ApexClass:LayoutActivityActions, ApexClass:HealthCheckFixes')
private class LayoutActivityActionsTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	private static String layoutName(String objectName, String layout) {
		String obj = objectName.endsWith('__c') ? NamespaceUtil.qualify(objectName) : objectName;
		return obj + '-' + NamespaceUtil.qualify(layout);
	}

	/** A layout in the org with these actions, in order, or with no action list when null. */
	private static Metadata.Layout layout(String objectName, String name, List<String> actions) {
		Metadata.Layout result = new Metadata.Layout();
		result.fullName = layoutName(objectName, name);
		if (actions != null) {
			result.platformActionList = new Metadata.PlatformActionList();
			result.platformActionList.actionListContext = Metadata.PlatformActionListContextEnum.Record;
			result.platformActionList.platformActionListItems = new List<Metadata.PlatformActionListItem>();
			for (String action : actions) {
				Metadata.PlatformActionListItem item = new Metadata.PlatformActionListItem();
				item.actionName = action;
				item.actionType = Metadata.PlatformActionTypeEnum.StandardButton;
				item.sortOrder = result.platformActionList.platformActionListItems.size();
				result.platformActionList.platformActionListItems.add(item);
			}
		}
		LayoutActivityActions.layoutsForTest.put(result.fullName, result);
		return result;
	}

	/**
	 * Core's layout already has all three; a module lists Widget (two other actions), Gadget
	 * (Log a Call only), Gizmo (no action list, so it shows the global actions and is left
	 * alone) and a layout this org does not have.
	 */
	private static void anOrgWithLayouts() {
		ModuleSettings.stubbedModules = new List<Setting_Module__mdt>{
			new Setting_Module__mdt(
				DeveloperName = 'TestMod',
				Settings_Object__c = 'Test_Mod_Settings__c',
				Key_Prefix__c = 'TestMod',
				Activity_Layouts__c = 'Widget__c-Widget Layout; Gadget__c-Gadget Layout;Gizmo__c-Gizmo Layout;Gone__c-Gone Layout'
			)
		};
		ModuleSettings.clearCache();
		layout(
			'Account',
			'Household and Organization Layout',
			new List<String>{ 'Edit', 'LogACall', 'NewTask', 'NewEvent' }
		);
		layout('Widget__c', 'Widget Layout', new List<String>{ 'Edit', 'Delete' });
		layout('Gadget__c', 'Gadget Layout', new List<String>{ 'LogACall' });
		layout('Gizmo__c', 'Gizmo Layout', null);
	}

	private static Metadata.Layout deployed(String objectName, String name) {
		for (Metadata.Layout each : LayoutActivityActions.deployedForTest) {
			if (each.fullName == layoutName(objectName, name)) {
				return each;
			}
		}
		return null;
	}

	private static List<String> actionsOf(Metadata.Layout layout) {
		List<String> names = new List<String>();
		for (Metadata.PlatformActionListItem item : layout.platformActionList.platformActionListItems) {
			names.add(item.actionName + ':' + item.sortOrder);
		}
		return names;
	}

	@IsTest
	static void theFixAddsOnlyWhatIsMissingToTheLayoutsTheFindingNamed() {
		System.runAs(TestUsers.admin()) {
			User maria = HealthCheckTestHelper.mariaWithManageSettings();
			anOrgWithLayouts();

			System.runAs(maria) {
				HealthCheckService.Finding finding = new LayoutActivityActions.MissingCheck().run();
				Assert.areEqual(
					new List<String>{ 'Gadget Layout', 'Widget Layout' },
					finding.fixScope,
					'Core layout has all three; the listless and the missing layouts are skipped'
				);

				Test.startTest();
				String outcome = HealthCheckFixes.apply(LayoutActivityActions.FIX_KEY, finding.fixScope);
				Assert.isNull(new LayoutActivityActions.MissingCheck().run(), 'Queued: the next run shows it');
				Test.stopTest();

				Assert.isTrue(outcome.contains('Gadget Layout, Widget Layout'), 'Says which');
				Assert.areEqual(2, LayoutActivityActions.deployedForTest.size(), 'One container of two');
				Assert.areEqual(
					new List<String>{ 'Edit:0', 'Delete:1', 'LogACall:2', 'NewTask:3', 'NewEvent:4' },
					actionsOf(deployed('Widget__c', 'Widget Layout')),
					'Appended after the others'
				);
				Assert.areEqual(
					new List<String>{ 'LogACall:0', 'NewTask:1', 'NewEvent:2' },
					actionsOf(deployed('Gadget__c', 'Gadget Layout')),
					'Only the two it lacked'
				);
				Assert.areEqual(
					Metadata.PlatformActionTypeEnum.QuickAction,
					deployed('Widget__c', 'Widget Layout').platformActionList.platformActionListItems[2].actionType,
					'As quick actions'
				);
				Assert.isNull(
					deployed('Gizmo__c', 'Gizmo Layout'),
					'A layout showing the global actions is left alone'
				);
				Assert.isNull(deployed('Account', 'Household and Organization Layout'), 'Left alone');
			}
		}
	}

	@IsTest
	static void nothingIsFoundOrDeployedWhenEveryLayoutHasThem() {
		System.runAs(TestUsers.admin()) {
			layout(
				'Account',
				'Household and Organization Layout',
				new List<String>{ 'NewEvent', 'NewTask', 'LogACall' }
			);

			Assert.isNull(new LayoutActivityActions.MissingCheck().run(), 'No finding');
			Assert.isTrue(LayoutActivityActions.fixScope().isEmpty(), 'No scope');
			Assert.isNull(LayoutActivityActions.addNow(), 'No deployment');
			Assert.isTrue(LayoutActivityActions.deployedForTest.isEmpty(), 'Nothing deployed');
		}
	}

	@IsTest
	static void theFixNeedsManageBarnCrmSettings() {
		System.runAs(TestUsers.admin()) {
			User priya = HealthCheckTestHelper.priyaWithoutManageSettings();
			anOrgWithLayouts();

			System.runAs(priya) {
				Test.startTest();
				try {
					HealthCheckFixes.apply(
						LayoutActivityActions.FIX_KEY,
						new List<String>{ 'Gadget Layout', 'Gizmo Layout', 'Widget Layout' }
					);
					Assert.fail('Health Check refuses Priya');
				} catch (AuraHandledException expected) {
					Assert.isNotNull(expected.getMessage(), 'With a sentence');
				}
				Test.stopTest();
			}
			Assert.isTrue(LayoutActivityActions.deployedForTest.isEmpty(), 'Nothing deployed');
		}
	}

	@IsTest
	static void aRefusedDeploymentIsLoggedAndNothingChanges() {
		System.runAs(TestUsers.admin()) {
			anOrgWithLayouts();
			LayoutActivityActions.refusalForTest = new System.CalloutException('Not allowed');

			Test.startTest();
			Id deploymentId = LayoutActivityActions.addNow();
			Test.stopTest();

			Assert.isNull(deploymentId, 'Refused');
			Assert.isTrue(LayoutActivityActions.deployedForTest.isEmpty(), 'Nothing deployed');
			Assert.areEqual(
				1,
				[SELECT COUNT() FROM Error_Log__c WHERE Context__c = :LayoutActivityActions.ERROR_CONTEXT],
				'The refusal is logged'
			);
		}
	}

	@IsTest
	static void aFailedDeploymentIsLoggedAndASuccessIsNot() {
		System.runAs(TestUsers.admin()) {
			Metadata.DeployResult failed = new Metadata.DeployResult();
			failed.status = Metadata.DeployStatus.Failed;
			failed.errorMessage = 'No QuickAction named LogACall found';
			Metadata.DeployResult succeeded = new Metadata.DeployResult();
			succeeded.status = Metadata.DeployStatus.Succeeded;

			Test.startTest();
			new LayoutActivityActions.AddedCallback('Widget Layout').handleResult(succeeded, null);
			new LayoutActivityActions.AddedCallback('Widget Layout').handleResult(failed, null);
			Test.stopTest();

			List<Error_Log__c> entries = [
				SELECT Message__c
				FROM Error_Log__c
				WHERE Context__c = :LayoutActivityActions.ERROR_CONTEXT
			];
			Assert.areEqual(1, entries.size(), 'Only the failure');
			Assert.isTrue(entries[0].Message__c.contains('No QuickAction named LogACall found'), 'With the reason');
		}
	}

	@IsTest
	static void firstRunSetupIsNotStoppedWhenTheOrgIsBusy() {
		System.runAs(TestUsers.admin()) {
			AsyncStarter.busyForTest = true;

			LayoutActivityActions.startQuietly();

			Assert.isNull(new LayoutActivityActions.MissingCheck().run(), 'Nothing found, nothing thrown');
		}
	}
}

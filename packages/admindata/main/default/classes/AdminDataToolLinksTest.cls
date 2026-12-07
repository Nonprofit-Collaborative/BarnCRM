/**
 * The archive, backup and advanced duplicate tools reach Core's pages and nightly run through
 * their seams: tiles for Data Manager and Duplicate Manager, each shown only to someone the
 * tool lets in, and the Backup Sets and Archive Rules nightly steps.
 */
@IsTest(testFor='ApexClass:AdminDataToolLinks, ApexClass:AdminDataNightlyJobProvider')
private class AdminDataToolLinksTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	/** The links as JSON maps, so the test reads Core's `@AuraEnabled` fields without Core types. */
	private static List<Map<String, Object>> asMaps(List<ToolLink> links) {
		List<Map<String, Object>> result = new List<Map<String, Object>>();
		for (Object link : (List<Object>) JSON.deserializeUntyped(JSON.serialize(links))) {
			result.add((Map<String, Object>) link);
		}
		return result;
	}

	private static Map<String, Map<String, Object>> byName(List<ToolLink> links) {
		Map<String, Map<String, Object>> result = new Map<String, Map<String, Object>>();
		for (Map<String, Object> link : asMaps(links)) {
			result.put((String) link.get('name'), link);
		}
		return result;
	}

	@IsTest
	static void anAdministratorGetsBackupSetsAndArchivedRecordsOnDataManager() {
		System.runAs(TestUsers.admin()) {
			Map<String, Map<String, Object>> links = byName(new AdminDataToolLinks().toolLinks(ToolLink.DATA_MANAGER));

			Map<String, Object> backup = links.get(AdminDataToolLinks.BACKUP);
			Assert.isNotNull(backup, 'Backup Sets: ' + links.keySet());
			Assert.areEqual(AdminDataToolLinks.ARCHIVE_TAB, backup.get('tabName'));
			Assert.areEqual(AdminDataToolLinks.BACKUP, backup.get('panel'));
			Assert.areEqual(BarnHelp.text('AdminData', 'Core_DataManager_BackupTitle'), backup.get('label'));
			Assert.isFalse(links.containsKey(AdminDataToolLinks.ARCHIVE), 'Archive Rules needs Bulk Delete Records');
			Assert.areEqual(ArchiveViewerService.allowed(), links.containsKey(AdminDataToolLinks.ARCHIVED));
		}
	}

	@IsTest
	static void anArchivistGetsArchiveRules() {
		User archivist = TestUsers.withPermissionSets(new List<String>{ TestUsers.CORE_ADMIN, 'BarnCRM_Bulk_Delete' });
		System.runAs(archivist) {
			Map<String, Map<String, Object>> links = byName(new AdminDataToolLinks().toolLinks(ToolLink.DATA_MANAGER));
			Assert.isTrue(links.containsKey(AdminDataToolLinks.ARCHIVE), 'Archive Rules: ' + links.keySet());
			Assert.areEqual(AdminDataToolLinks.ARCHIVE, links.get(AdminDataToolLinks.ARCHIVE).get('panel'));
		}
	}

	@IsTest
	static void anAdministratorGetsAutoMergeAndMergeRecordsOnDuplicateMatching() {
		System.runAs(TestUsers.admin()) {
			List<Map<String, Object>> links = asMaps(new AdminDataToolLinks().toolLinks(ToolLink.DUPLICATE_MATCHING));

			Assert.areEqual(2, links.size());
			Assert.areEqual(AdminDataToolLinks.AUTO_MERGE, links[0].get('name'));
			Assert.areEqual(AdminDataToolLinks.MERGE_RECORDS, links[1].get('name'));
			Assert.areEqual(AdminDataToolLinks.DUPLICATES_TAB, links[1].get('tabName'));
			Assert.areEqual(System.Label.Core_GenericMerge_Tab, links[1].get('label'));
			Assert.isTrue(
				new AdminDataToolLinks().toolLinks('NoSuchPage').isEmpty(),
				'Nothing for a page it does not know'
			);
		}
	}

	@IsTest
	static void staffGetNoAdministratorTools() {
		User staff = TestUsers.standardUserWith(
			'AdminToolsStaff',
			new List<String>{ 'BarnCRM_Record_Finder_And_Export' }
		);
		System.runAs(staff) {
			Map<String, Map<String, Object>> links = byName(new AdminDataToolLinks().toolLinks(ToolLink.DATA_MANAGER));
			Assert.isFalse(links.containsKey(AdminDataToolLinks.BACKUP), 'Backup Sets is an administrator tool');
			Assert.isFalse(links.containsKey(AdminDataToolLinks.ARCHIVE), 'Archive Rules too');
			Assert.isTrue(new AdminDataToolLinks().toolLinks(ToolLink.DUPLICATE_MATCHING).isEmpty(), 'No merge tools');
		}
	}

	@IsTest
	static void theCatalogFindsTheToolsAndTheNightlySteps() {
		System.runAs(TestUsers.admin()) {
			Boolean toolsFound = false;
			for (Object provider : ModuleExtensions.all(ToolLinkProvider.class)) {
				toolsFound = toolsFound || provider instanceof AdminDataToolLinks;
			}
			Assert.isTrue(toolsFound, 'Registered in the module catalog');

			Set<String> keys = new Set<String>();
			for (NightlyStep step : new AdminDataNightlyJobProvider().nightlySteps()) {
				keys.add(step.key);
			}
			Assert.isTrue(keys.contains(BackupSetSchedule.step().key), 'Backup Sets: ' + keys);
			Assert.isTrue(keys.contains(ArchiveRulesStep.step().key), 'Archive Rules: ' + keys);
			Set<String> registered = new Set<String>();
			for (NightlyStep step : NightlyJobs.steps()) {
				registered.add(step.key);
			}
			Assert.isTrue(registered.containsAll(keys), 'The nightly run takes both: ' + registered);
		}
	}
}

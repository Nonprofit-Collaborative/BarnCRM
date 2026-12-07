/**
 * The archive, backup and advanced duplicate tools on the pages that open them
 * (`ToolLinkProvider`): Backup Sets, Archive Rules and Archived Records as Data Manager tiles
 * that open the Archive and Backup tab, and Auto-Merge and Merge Records under Duplicate
 * Matching's More Duplicate Tools, which open the Advanced Duplicates tab. Each tile shows only
 * to someone its tool would let in; the tools keep their own server checks.
 */
@NamespaceAccessible
public with sharing class AdminDataToolLinks implements ToolLinkProvider {
	@TestVisible
	private static final String ARCHIVE_TAB = 'Archive_And_Backup';
	@TestVisible
	private static final String DUPLICATES_TAB = 'Advanced_Duplicates';
	/** The panels of each tab, as their tiles are named and the tab's `panel` state reads them. */
	@TestVisible
	private static final String BACKUP = 'backup';
	@TestVisible
	private static final String ARCHIVE = 'archive';
	@TestVisible
	private static final String ARCHIVED = 'archived';
	@TestVisible
	private static final String AUTO_MERGE = 'autoMerge';
	@TestVisible
	private static final String MERGE_RECORDS = 'mergeRecords';
	private static final String SETTINGS = 'Manage_BarnCRM_Settings';

	@NamespaceAccessible
	public AdminDataToolLinks() {
		return;
	}

	public List<ToolLink> toolLinks(String page) {
		if (page == ToolLink.DATA_MANAGER) {
			return dataManagerLinks();
		}
		if (page == ToolLink.DUPLICATE_MATCHING) {
			return duplicateLinks();
		}
		return new List<ToolLink>();
	}

	/**
	 * Backup Sets for administrators who may find records (restoring is an import); Archive
	 * Rules for BarnCRM Admin or Archive Admin holders who may find and bulk delete, since rules
	 * delete; Archived Records for holders of the big object's grant.
	 */
	private static List<ToolLink> dataManagerLinks() {
		List<ToolLink> links = new List<ToolLink>();
		Boolean canFind = has('Record_Finder_And_Export');
		Boolean canManageSettings = has(SETTINGS);
		if (canFind && canManageSettings) {
			links.add(
				link(
					BACKUP,
					BarnHelp.text('AdminData', 'Core_DataManager_BackupTitle'),
					BarnHelp.text('AdminData', 'Core_DataManager_BackupText'),
					'standard:database'
				)
			);
		}
		if (canFind && (canManageSettings || has('Manage_Archive')) && has('Bulk_Delete_Records')) {
			links.add(
				link(
					ARCHIVE,
					BarnHelp.text('AdminData', 'Core_ArchiveRules_Title'),
					BarnHelp.text('AdminData', 'Core_DataManager_ArchiveText'),
					'standard:shipment'
				)
			);
		}
		if (ArchiveViewerService.allowed()) {
			links.add(
				link(
					ARCHIVED,
					BarnHelp.text('AdminData', 'Core_ArchiveViewer_Title'),
					BarnHelp.text('AdminData', 'Core_DataManager_ArchivedText'),
					'standard:record_lookup'
				)
			);
		}
		return links;
	}

	private static ToolLink link(String panel, String label, String description, String iconName) {
		return new ToolLink(panel, label, description, iconName, ARCHIVE_TAB, panel);
	}

	/** Auto-Merge and Merge Records need Manage BarnCRM Settings, as merging from the review list does. */
	private static List<ToolLink> duplicateLinks() {
		List<ToolLink> links = new List<ToolLink>();
		if (!has(SETTINGS)) {
			return links;
		}
		links.add(
			new ToolLink(
				AUTO_MERGE,
				System.Label.Core_AutoMerge_Tab,
				BarnHelp.text('AdminData', 'Core_DuplicateMatching_AutoMergeText'),
				'standard:merge',
				DUPLICATES_TAB,
				AUTO_MERGE
			)
		);
		links.add(
			new ToolLink(
				MERGE_RECORDS,
				System.Label.Core_GenericMerge_Tab,
				BarnHelp.text('AdminData', 'Core_DuplicateMatching_MergeRecordsText'),
				'standard:record',
				DUPLICATES_TAB,
				MERGE_RECORDS
			)
		);
		return links;
	}

	private static Boolean has(String permission) {
		return FeatureManagement.checkPermission(permission);
	}
}

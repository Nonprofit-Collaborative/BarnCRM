/**
 * The Apex surface of the Migration Assistant tab: what the tab offers, a kit's view
 * and the three actions that move its run on. Loading, results and undo of an import step are
 * the Super Importer's own (`ImportController`), reached through the pass-throughs at the end,
 * since a component may call only Apex in its own package; each keeps Core's checks and errors.
 * Every other method needs Manage BarnCRM Settings, checked in `MigrationKitService` and
 * `NpspHouseholdAdoptionService`.
 */
public with sharing class MigrationController {
	private static final UserErrors.Screen ERRORS = new UserErrors.Screen(
		'MigrationController',
		null,
		Label.Core_UnexpectedError
	);

	/** What the tab offers here: the kits and the two household tools. */
	public class Home {
		@AuraEnabled
		public List<IntegrationAppService.KitRef> kits;
		/** Adopt NPSP Households applies here (NPSP detected, or a run to undo). */
		@AuraEnabled
		public Boolean npspHouseholds;
		/** Convert Nonprofit Cloud Households applies here (Nonprofit Cloud households found, or a run to undo). */
		@AuraEnabled
		public Boolean npcHouseholds;
	}

	@AuraEnabled
	public static Home getHome() {
		try {
			Home home = new Home();
			home.kits = MigrationKitService.offeredKits();
			home.npspHouseholds = NpspHouseholdAdoptionService.isOffered();
			home.npcHouseholds = NpspHouseholdAdoptionService.isNpcOffered();
			return home;
		} catch (Exception e) {
			throw ERRORS.wrap(e);
		}
	}

	/** Not cacheable, so Refresh reads the run and the source again. */
	@AuraEnabled
	public static MigrationKitService.KitView getKit(String kitKey) {
		try {
			return MigrationKitService.view(kitKey);
		} catch (Exception e) {
			throw ERRORS.wrap(e);
		}
	}

	/** Starts an import step: reads the source into a preview. */
	@AuraEnabled
	public static MigrationKitService.KitView startStep(String kitKey, String stepKey) {
		try {
			MigrationKitService.startStep(kitKey, stepKey);
			return MigrationKitService.view(kitKey);
		} catch (Exception e) {
			throw ERRORS.wrap(e);
		}
	}

	/** Marks a tool step done, or not done. */
	@AuraEnabled
	public static MigrationKitService.KitView setToolStep(String kitKey, String stepKey, Boolean done) {
		try {
			MigrationKitService.markToolStep(kitKey, stepKey, done);
			return MigrationKitService.view(kitKey);
		} catch (Exception e) {
			throw ERRORS.wrap(e);
		}
	}

	/** Ticks or unticks a retire checklist item. */
	@AuraEnabled
	public static MigrationKitService.KitView setChecklistItem(String kitKey, String itemKey, Boolean ticked) {
		try {
			MigrationKitService.tick(kitKey, itemKey, ticked);
			return MigrationKitService.view(kitKey);
		} catch (Exception e) {
			throw ERRORS.wrap(e);
		}
	}

	@AuraEnabled
	public static ImportController.BatchView getBatch(String batchId) {
		return ImportController.batch(batchId);
	}

	@AuraEnabled
	public static List<ImportController.ChangedValue> getChangedValues(String batchId) {
		return ImportController.changedValues(batchId);
	}

	@AuraEnabled
	public static ImportController.RowPage getRowPage(
		String batchId,
		String status,
		Database.PaginationCursor cursor,
		Integer startIndex,
		Integer pageSize
	) {
		return ImportController.rowPage(batchId, status, cursor, startIndex, pageSize);
	}

	@AuraEnabled
	public static ImportUndoService.Preview previewUndo(String batchId) {
		return ImportController.undoPreview(batchId);
	}

	@AuraEnabled
	public static ImportController.BatchView startCommit(String batchId) {
		return ImportController.commitBatch(batchId);
	}

	@AuraEnabled
	public static ImportController.BatchView startUndo(String batchId, Integer confirmedTotal) {
		return ImportController.undoBatch(batchId, confirmedTotal);
	}
}

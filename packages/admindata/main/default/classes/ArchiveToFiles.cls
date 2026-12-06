/**
 * The Files destination of an archive rule: Archive by Query
 * unchanged. The records, with the related records the delete takes with them, are saved as CSV
 * parts in the running person's Files, then deleted as a bulk delete; the Recycle Bin is emptied
 * of them only when the rule says so.
 */
public with sharing class ArchiveToFiles implements ArchiveDestination {
	public String key() {
		return ArchiveRules.FILES;
	}

	public String unavailableReason() {
		return null;
	}

	public Import_Batch__c start(ArchiveRun run) {
		return BulkDeleteService.startArchive(run.queryJson, run.confirmedCount, run.emptyConfirmedCount());
	}
}

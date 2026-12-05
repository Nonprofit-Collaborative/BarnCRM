/**
 * The Files destination of an archive rule: Archive by Query
 * unchanged. The records are saved as CSV parts in the running person's Files, then deleted as a
 * bulk delete; the Recycle Bin is left as it is.
 */
public with sharing class ArchiveToFiles implements ArchiveDestination {
	public String key() {
		return ArchiveRules.FILES;
	}

	public String unavailableReason() {
		return null;
	}

	public Import_Batch__c start(ArchiveRun run) {
		return BulkDeleteService.startArchive(run.queryJson, run.confirmedCount, null);
	}
}

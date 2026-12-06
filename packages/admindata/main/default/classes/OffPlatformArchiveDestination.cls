/**
 * The Off Platform destination of an archive rule: Archive by Query with its file sent to the
 * installed backup destination (`OffPlatformDestination`, from a module such as BarnCRM Integration Builder)
 * before anything is deleted. Usable only while a destination is installed and ready for the
 * running user.
 */
public with sharing class OffPlatformArchiveDestination implements ArchiveDestination {
	public String key() {
		return ArchiveRules.OFF_PLATFORM;
	}

	public String unavailableReason() {
		OffPlatformSendBatch.Status status = OffPlatformSendBatch.status();
		return status.isAvailable()
			? status.noteText()
			: BarnHelp.text('AdminData', 'Core_ArchiveRules_OffPlatformMissing');
	}

	public Import_Batch__c start(ArchiveRun run) {
		String reason = unavailableReason();
		if (reason != null) {
			throw new ArchiveRules.ArchiveRuleException(reason);
		}
		return BulkDeleteService.startArchive(
			run.queryJson,
			run.confirmedCount,
			run.emptyConfirmedCount(),
			OffPlatformSendBatch.OFF_PLATFORM
		);
	}
}

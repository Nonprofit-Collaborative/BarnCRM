/**
 * Backup Sets' `ExportFinishHandler`: a run's export completes its Backup job
 * (`BackupSetService.afterExport`), and sending its parts off platform records what was sent and
 * what waits (`BackupSetService.afterSent`). Core's export batches build it by name.
 */
@NamespaceAccessible
public with sharing class BackupSetExportFinish implements ExportFinishHandler {
	@NamespaceAccessible
	public BackupSetExportFinish() {
		return;
	}

	public void afterExport(ExportFinish result) {
		BackupSetService.afterExport(
			result.jobId,
			result.failed,
			result.rows,
			result.parts,
			result.firstDocumentId,
			result.firstTitle,
			result.full,
			result.documentIds
		);
	}

	public void afterSent(Id jobId, List<Id> sent, List<Id> waiting, List<String> failures) {
		BackupSetService.afterSent(jobId, sent, waiting, failures);
	}
}

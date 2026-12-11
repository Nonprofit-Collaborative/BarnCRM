/**
 * Archive by Query's `ExportFinishHandler`: the archive's export starts the delete of at most
 * the rows its file holds (`BulkDeleteService.afterArchiveExport`), and an off-platform archive
 * deletes only once every part was sent (`BulkDeleteService.afterArchiveSent`).
 */
public with sharing class BulkDeleteExportFinish implements ExportFinishHandler {
	public BulkDeleteExportFinish() {
		return;
	}

	public void afterExport(ExportFinish result) {
		BulkDeleteService.afterArchiveExport(
			result.jobId,
			result.failed,
			result.rows,
			result.firstTitle,
			result.documentIds
		);
	}

	public void afterSent(Id jobId, List<Id> sent, List<Id> waiting, List<String> failures) {
		BulkDeleteService.afterArchiveSent(jobId, sent, waiting, failures);
	}
}

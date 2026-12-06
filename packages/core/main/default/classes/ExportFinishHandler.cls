/**
 * What happens when a data job's export to Files ends (`FindExportBatch`), and when its parts
 * have been sent off platform (`OffPlatformSendBatch`). The tool that starts the job hands
 * the batches its handler class, which they keep by name and build when they finish
 * (`ExportFinish.handler`), so Core names no module class. Bulk Delete's Archive by Query
 * registers `BulkDeleteExportFinish`; a module that exports through Core registers its own.
 *
 * A class implementing it outside Core must be `@NamespaceAccessible` and `public`, with a
 * public no-argument constructor that is `@NamespaceAccessible` too.
 */
@NamespaceAccessible
public interface ExportFinishHandler {
	/** The export ended: its files written in full, or failed. Never throws. */
	void afterExport(ExportFinish result);

	/**
	 * Sending the export's parts off platform ended: the parts sent, the parts still waiting,
	 * and why they wait. Never throws.
	 */
	void afterSent(Id jobId, List<Id> sent, List<Id> waiting, List<String> failures);
}

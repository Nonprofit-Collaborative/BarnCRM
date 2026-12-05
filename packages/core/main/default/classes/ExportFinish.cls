/**
 * How a data job's export to Files ended, as `FindExportBatch` hands it to the job's
 * `ExportFinishHandler`, and where that handler is found: by the class name the batches keep,
 * built with `NamespaceUtil.build`. A handler whose package is not installed is logged against
 * the job and skipped.
 */
@NamespaceAccessible
public with sharing class ExportFinish {
	private static final String CONTEXT = 'ExportFinish';

	/** The data job the export belongs to. */
	@NamespaceAccessible
	public Id jobId;
	/** True when the export stopped before every row was written; the files are then incomplete. */
	@NamespaceAccessible
	public Boolean failed = false;
	@NamespaceAccessible
	public Integer rows = 0;
	@NamespaceAccessible
	public Integer parts = 0;
	@NamespaceAccessible
	public Id firstDocumentId;
	/** The first part's title, which names the export's files. */
	@NamespaceAccessible
	public String firstTitle;
	/** True when the export stopped at its row limit. */
	@NamespaceAccessible
	public Boolean full = false;
	/** Every part written, in order, so the files can be found again. */
	@NamespaceAccessible
	public List<Id> documentIds = new List<Id>();

	/** The name the batches keep for a handler class, or null for none. */
	@NamespaceAccessible
	public static String nameOf(Type handler) {
		return handler == null ? null : handler.getName();
	}

	/**
	 * The handler with this class name, built now, or null when there is none or its package is
	 * not installed; a missing handler is logged against the job.
	 */
	@NamespaceAccessible
	public static ExportFinishHandler handler(String className, Id jobId) {
		if (String.isBlank(className)) {
			return null;
		}
		ExportFinishHandler found = (ExportFinishHandler) NamespaceUtil.build(
			className,
			ExportFinishHandler.class,
			CONTEXT
		);
		if (found == null) {
			ErrorLogger.logMessage(
				'No export finish handler ' + className + ' is installed.',
				CONTEXT,
				ErrorLogger.SEVERITY_ERROR,
				jobId
			);
		}
		return found;
	}
}

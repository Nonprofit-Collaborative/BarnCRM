/**
 * The Import Files panel's controller (`filesImport`): thin, plain
 * shapes; the rules and permission checks are in `FilesImportService`.
 */
public with sharing class FilesImportController {
	private static final UserErrors.Screen ERRORS = new UserErrors.Screen(
		null,
		null,
		System.Label.Core_UnexpectedError
	);

	/** The record Ids among those given that name no record the person can see. */
	@AuraEnabled
	public static List<String> check(List<String> recordIds) {
		try {
			return FilesImportService.unseen(recordIds);
		} catch (Exception e) {
			throw ERRORS.wrap(e, 'FilesImportController.check');
		}
	}

	/** Starts a load; returns the job's Id. */
	@AuraEnabled
	public static Id start(String fileName, Integer rowCount) {
		try {
			return FilesImportService.start(fileName, rowCount).Id;
		} catch (Exception e) {
			throw ERRORS.wrap(e, 'FilesImportController.start');
		}
	}

	/**
	 * Saves one group of files.
	 *
	 * @param filesJson the List<IncomingFile> as JSON text: a namespaced org fills an Apex-class
	 *        parameter with empty values, so the component sends JSON.stringify of it
	 */
	@AuraEnabled
	public static FilesImportService.GroupResult addFiles(Id jobId, String filesJson) {
		try {
			return FilesImportService.addFiles(jobId, filesFrom(filesJson));
		} catch (Exception e) {
			throw ERRORS.wrap(e, 'FilesImportController.addFiles');
		}
	}

	private static List<FilesImportService.IncomingFile> filesFrom(String filesJson) {
		if (String.isBlank(filesJson)) {
			return null;
		}
		Type listType = List<FilesImportService.IncomingFile>.class;
		return (List<FilesImportService.IncomingFile>) JSON.deserialize(filesJson, listType);
	}

	/** Ends a load. */
	@AuraEnabled
	public static FilesImportService.JobView finish(Id jobId) {
		try {
			return FilesImportService.finish(jobId);
		} catch (Exception e) {
			throw ERRORS.wrap(e, 'FilesImportController.finish');
		}
	}

	/** Undoes a load, after the person typed the number of files it saved. */
	@AuraEnabled
	public static FilesImportService.JobView undo(Id jobId, Integer confirmedFiles) {
		try {
			return FilesImportService.undo(jobId, confirmedFiles);
		} catch (Exception e) {
			throw ERRORS.wrap(e, 'FilesImportController.undo');
		}
	}

	/** The newest files jobs, or null for someone who may not import files. */
	@AuraEnabled
	public static List<FilesImportService.JobView> getJobs() {
		try {
			return FilesImportService.allowed() ? FilesImportService.jobs() : null;
		} catch (Exception e) {
			throw ERRORS.wrap(e, 'FilesImportController.getJobs');
		}
	}
}

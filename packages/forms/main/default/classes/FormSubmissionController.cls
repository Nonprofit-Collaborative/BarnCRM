/**
 * The Submission panel: Process Again for a submission held for review or failed.
 * The panel reads the submission, its answers by question and what it wrote through
 * GraphQL and shapes them in `c/formSubmissionModel`. Thin by design;
 * everything runs as the person.
 */
public with sharing class FormSubmissionController {
	private static final String CONTEXT = 'FormSubmissionController';

	/** Processes a held or failed submission again with the person and organization set on it. */
	@AuraEnabled
	public static FormSubmitService.Result processAgain(Id submissionId) {
		try {
			return FormSubmitService.reprocess(submissionId);
		} catch (FormSubmitService.FormException e) {
			throw UserErrors.message(e.getMessage());
		} catch (Exception e) {
			throw UserErrors.wrap(e, CONTEXT + '.processAgain', true);
		}
	}
}

/**
 * What a module hears about one processed form submission. Plain values only, so neither Forms nor the module needs
 * the other's types.
 */
@NamespaceAccessible
public with sharing class FormSubmissionReceipt {
	/** The form filled in. */
	@NamespaceAccessible
	public Id formId;
	/** The form's name, for a message or a log line. */
	@NamespaceAccessible
	public String formName;
	/** The Form Submission record. */
	@NamespaceAccessible
	public Id submissionId;
	/** The module's record the form was filled from. */
	@NamespaceAccessible
	public Id contextRecordId;
	/** The person matched or created, or null when the form writes no person. */
	@NamespaceAccessible
	public Id personId;
	/** The organization matched or created, or null when the form writes none. */
	@NamespaceAccessible
	public Id organizationId;
	/** The answers that counted (hidden questions left out), by field key. */
	@NamespaceAccessible
	public Map<String, Object> answers = new Map<String, Object>();
	/** Every record the submission wrote or matched, by the record key the form gives it. */
	@NamespaceAccessible
	public Map<String, Id> recordIds = new Map<String, Id>();
	/**
	 * True when the answers came from a public link that carried no checked signed claim, so the
	 * person was matched only by what was typed: a module must not change that person's records
	 * from it. False for staff, signed links and signed-in callers.
	 */
	@NamespaceAccessible
	public Boolean anonymous = false;

	@NamespaceAccessible
	public FormSubmissionReceipt() {
		// Filled in field by field by the Forms module.
	}
}

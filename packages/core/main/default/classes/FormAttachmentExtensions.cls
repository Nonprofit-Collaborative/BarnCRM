/**
 * Finds the form attachment extensions modules installed: Event Management's registrations, Volunteers' shift sign-ups and personal
 * page, Scholarships' applications and reports and Giving's donation pages,
 * each registered in its catalog row (`ModuleExtensions`). A failure is logged: a form must be
 * filled in and processed whatever a module does.
 */
@NamespaceAccessible
public with sharing class FormAttachmentExtensions {
	/** Every installed extension, in catalog order. */
	@NamespaceAccessible
	public static List<FormAttachmentExtension> installed() {
		List<FormAttachmentExtension> found = new List<FormAttachmentExtension>();
		for (Object extension : ModuleExtensions.all(FormAttachmentExtension.class)) {
			found.add((FormAttachmentExtension) extension);
		}
		return found;
	}

	/** The form a module attached to this record, or null when none did. */
	@NamespaceAccessible
	public static Id formFor(Id contextRecordId) {
		if (contextRecordId == null) {
			return null;
		}
		for (FormAttachmentExtension extension : handling(contextRecordId)) {
			try {
				Id formId = extension.formFor(contextRecordId);
				if (formId != null) {
					return formId;
				}
			} catch (Exception failed) {
				ErrorLogger.log(failed, 'FormAttachmentExtensions.formFor', contextRecordId);
			}
		}
		return null;
	}

	/** Whether a module asks that a public link to this record carry a signed claim. */
	@NamespaceAccessible
	public static Boolean signedClaimRequired(Id contextRecordId) {
		if (contextRecordId == null) {
			return false;
		}
		for (FormAttachmentExtension extension : handling(contextRecordId)) {
			try {
				if (extension.signedClaim(contextRecordId) == true) {
					return true;
				}
			} catch (Exception failed) {
				ErrorLogger.log(failed, 'FormAttachmentExtensions.signedClaimRequired', contextRecordId);
				return true;
			}
		}
		return false;
	}

	/**
	 * Hands a processed submission to every extension that handles its context record's object.
	 * Each runs under its own savepoint: one that fails is rolled back and logged, and its message
	 * is returned so the submission can be marked for review. The form's own records stay.
	 *
	 * @return the failures' messages, empty when every extension took it
	 */
	@NamespaceAccessible
	public static List<String> notify(FormSubmissionReceipt receipt) {
		List<String> failures = new List<String>();
		if (receipt == null || receipt.contextRecordId == null) {
			return failures;
		}
		for (FormAttachmentExtension extension : handling(receipt.contextRecordId)) {
			System.Savepoint before = Database.setSavepoint();
			try {
				extension.received(receipt);
			} catch (Exception failed) {
				Database.rollback(before);
				ErrorLogger.log(failed, 'FormAttachmentExtensions.notify', receipt.submissionId);
				failures.add(failed.getMessage());
			}
		}
		return failures;
	}

	private static List<FormAttachmentExtension> handling(Id recordId) {
		Schema.SObjectType type = recordId.getSObjectType();
		List<FormAttachmentExtension> found = new List<FormAttachmentExtension>();
		for (FormAttachmentExtension extension : installed()) {
			try {
				if (extension.handles(type) == true) {
					found.add(extension);
				}
			} catch (Exception failed) {
				ErrorLogger.log(failed, 'FormAttachmentExtensions.handling', recordId);
			}
		}
		return found;
	}
}

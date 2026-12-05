/**
 * Finds the form catalog extension Forms installed,
 * or answers that there is none, the ordinary case in an org without Forms. Forms registers its
 * class in its catalog row (`ModuleExtensions`). A failure is logged: a module's page must load
 * whatever Forms does.
 */
@NamespaceAccessible
public with sharing class FormCatalogExtensions {
	/** Whether a module keeps forms. */
	@NamespaceAccessible
	public static Boolean isAvailable() {
		return first() != null;
	}

	/** The published forms that accept public answers; empty when no module keeps forms. */
	@NamespaceAccessible
	public static List<FormCatalogEntry> publicForms() {
		FormCatalogExtension extension = first();
		if (extension == null) {
			return new List<FormCatalogEntry>();
		}
		try {
			return extension.publicForms();
		} catch (Exception failed) {
			ErrorLogger.log(failed, 'FormCatalogExtensions.publicForms');
			return new List<FormCatalogEntry>();
		}
	}

	/** A form's questions in order; empty when unknown. */
	@NamespaceAccessible
	public static List<FormCatalogEntry> questions(Id formId) {
		FormCatalogExtension extension = first();
		if (extension == null || formId == null) {
			return new List<FormCatalogEntry>();
		}
		try {
			return extension.questions(formId);
		} catch (Exception failed) {
			ErrorLogger.log(failed, 'FormCatalogExtensions.questions', formId);
			return new List<FormCatalogEntry>();
		}
	}

	/** The public address of a form for a record, or null when there is none. */
	@NamespaceAccessible
	public static String publicLink(Id formId, Id contextRecordId) {
		FormCatalogExtension extension = first();
		if (extension == null || formId == null) {
			return null;
		}
		try {
			return extension.publicLink(formId, contextRecordId);
		} catch (Exception failed) {
			ErrorLogger.log(failed, 'FormCatalogExtensions.publicLink', formId);
			return null;
		}
	}

	private static FormCatalogExtension first() {
		return (FormCatalogExtension) ModuleExtensions.first(FormCatalogExtension.class);
	}
}

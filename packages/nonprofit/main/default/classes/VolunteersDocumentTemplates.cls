/**
 * Volunteers' document template kinds for Core's template store (`DocumentTemplateProvider`):
 * the hours letter and the certificate, one active template of each, changed by a person who
 * manages volunteers and holds edit access to templates (Volunteers Admin). A coordinator reads
 * them to send letters.
 *
 * `@NamespaceAccessible`, public, with a public no-argument constructor, because Core builds it
 * by name from the module catalog row.
 */
@NamespaceAccessible
public with sharing class VolunteersDocumentTemplates implements DocumentTemplateProvider {
	public static final String KIND_HOURS_LETTER = 'Hours letter';
	public static final String KIND_CERTIFICATE = 'Certificate';
	public static final Set<String> KINDS = new Set<String>{ KIND_HOURS_LETTER, KIND_CERTIFICATE };

	@NamespaceAccessible
	public VolunteersDocumentTemplates() {
		return;
	}

	public Set<String> kinds() {
		return KINDS;
	}

	public Set<String> oneActiveKinds() {
		return KINDS;
	}

	public Boolean canEdit(String kind) {
		return VolunteerHoursService.canManage();
	}
}

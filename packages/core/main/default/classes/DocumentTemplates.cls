/**
 * Every letter and document BarnCRM merges: one template store, one copy of the shipped
 * defaults, one token merge and one PDF renderer, for every module.
 *
 * A template is a `Document_Template__c` record whose Kind names the document it lays out. The
 * packages ship their defaults as `Document_Template_Default__mdt` rows, copied into the object
 * at install and at every upgrade, never changing a template the org already has. The module
 * that issues a kind (`DocumentTemplateProvider`) computes every value merged into it, escapes
 * it, and decides who may change its templates; nothing here knows what a receipt or a letter
 * is.
 */
@NamespaceAccessible
public with sharing class DocumentTemplates {
	/** Tokens written `{{Name}}`. */
	@NamespaceAccessible
	public static final String DOUBLE_BRACES = 'DoubleBraces';

	/** Tokens written `{Name}`. */
	@NamespaceAccessible
	public static final String SINGLE_BRACES = 'SingleBraces';

	private static final String INSTALL_CONTEXT = 'DocumentTemplates.installDefaultsDuringInstall';
	private static final Pattern DOUBLE_TOKEN = Pattern.compile('\\{\\{(\\w+)\\}\\}');
	private static final Pattern SINGLE_TOKEN = Pattern.compile('\\{(\\w+)\\}');
	private static final Integer TEMPLATE_LIMIT = 2000;

	/**
	 * True while this class writes templates itself (the shipped copies) or the trigger keeps
	 * one active per kind: the trigger's edit check passes those writes, whose values come from
	 * packaged metadata or are a deactivation the saver's own activation caused.
	 */
	@TestVisible
	private static Boolean systemWrite = false;

	/** Stands in for the shipped rows in tests, where no module's rows may be installed. */
	@TestVisible
	private static List<Document_Template_Default__mdt> shippedOverride;

	// ------------------------------------------------------------------------- reading

	/**
	 * The templates of these kinds the running user can see, by kind then name.
	 *
	 * @param activeOnly true for the active ones only
	 */
	@NamespaceAccessible
	public static List<Document_Template__c> templates(Set<String> kinds, Boolean activeOnly) {
		Boolean onlyActive = activeOnly == true;
		return [
			SELECT Id, Name, Kind__c, Body__c, Active__c, Template_Key__c
			FROM Document_Template__c
			WHERE Kind__c IN :kinds AND (Active__c = TRUE OR Active__c = :onlyActive)
			WITH USER_MODE
			ORDER BY Kind__c, Name
			LIMIT :TEMPLATE_LIMIT
		];
	}

	/** One template the running user can see, or null. */
	@NamespaceAccessible
	public static Document_Template__c template(Id templateId) {
		List<Document_Template__c> found = [
			SELECT Id, Name, Kind__c, Body__c, Active__c, Template_Key__c
			FROM Document_Template__c
			WHERE Id = :templateId
			WITH USER_MODE
			LIMIT 1
		];
		return found.isEmpty() ? null : found[0];
	}

	/**
	 * The active template of a kind, the most recently changed when there are several, or null.
	 *
	 * @param systemMode true for a background job that needs the template whether or not the
	 *        person who started it can read the template list; false reads as the user
	 */
	@NamespaceAccessible
	public static Document_Template__c activeTemplate(String kind, Boolean systemMode) {
		List<Document_Template__c> found = systemMode == true
			? [
					SELECT Id, Name, Kind__c, Body__c, Active__c, Template_Key__c
					FROM Document_Template__c
					WHERE Kind__c = :kind AND Active__c = TRUE
					WITH SYSTEM_MODE
					ORDER BY LastModifiedDate DESC
					LIMIT 1
			  ]
			: [
					SELECT Id, Name, Kind__c, Body__c, Active__c, Template_Key__c
					FROM Document_Template__c
					WHERE Kind__c = :kind AND Active__c = TRUE
					WITH USER_MODE
					ORDER BY LastModifiedDate DESC
					LIMIT 1
			  ];
		return found.isEmpty() ? null : found[0];
	}

	/**
	 * The name of every template of these kinds, whoever can see it. System mode: a person's
	 * erasure finds the files made from a template by the name that starts their titles, and
	 * must find them all.
	 */
	@NamespaceAccessible
	public static Set<String> templateNames(Set<String> kinds) {
		Set<String> names = new Set<String>();
		for (Document_Template__c template : [
			SELECT Name
			FROM Document_Template__c
			WHERE Kind__c IN :kinds
			WITH SYSTEM_MODE
			LIMIT :TEMPLATE_LIMIT
		]) {
			names.add(template.Name);
		}
		return names;
	}

	// ------------------------------------------------------------------ shipped defaults

	/**
	 * For a package's post-install script: copies every shipped template whose key the org does
	 * not have. Never throws, so an install cannot fail on it; a failure goes to the Error Log.
	 *
	 * @param context the calling script, so the Error Log entry names it
	 * @return the templates created, empty when there were none to create or the step failed
	 */
	@NamespaceAccessible
	public static List<Document_Template__c> installDefaultsDuringInstall(String context) {
		try {
			return materialize(null);
		} catch (Exception failed) {
			ErrorLogger.log(failed, String.isBlank(context) ? INSTALL_CONTEXT : context);
			return new List<Document_Template__c>();
		}
	}

	/**
	 * Copies the shipped templates of these kinds the org does not have, for a module's restore
	 * button or a first use. The caller checks its own permission first.
	 */
	@NamespaceAccessible
	public static List<Document_Template__c> materializeDefaults(Set<String> kinds) {
		return materialize(kinds == null ? new Set<String>() : kinds);
	}

	/**
	 * The copy itself. A shipped template whose key the org has is left exactly as the
	 * administrator left it, edited, switched off or given another name; one they deleted comes back. A copy
	 * arrives active unless its kind allows one active template and already has one.
	 *
	 * System mode: the install runs as the platform's package user, who holds no permission set,
	 * and every value written comes from packaged custom metadata. The read of the keys present
	 * is system mode too, so a person who cannot see a template never gets a second copy of it.
	 *
	 * @param kinds the kinds to copy, or null for every kind
	 */
	private static List<Document_Template__c> materialize(Set<String> kinds) {
		Set<String> keys = new Set<String>();
		Set<String> activeKinds = new Set<String>();
		for (Document_Template__c existing : [
			SELECT Template_Key__c, Kind__c, Active__c
			FROM Document_Template__c
			WITH SYSTEM_MODE
			LIMIT :TEMPLATE_LIMIT
		]) {
			if (String.isNotBlank(existing.Template_Key__c)) {
				keys.add(existing.Template_Key__c.toLowerCase());
			}
			if (existing.Active__c) {
				activeKinds.add(existing.Kind__c);
			}
		}
		Set<String> oneActive = oneActiveKinds();
		List<Document_Template__c> created = new List<Document_Template__c>();
		for (Document_Template_Default__mdt shipped : shipped()) {
			// A long text area cannot be required on custom metadata, so a default with no body
			// is skipped rather than copied into a template that could not be sent.
			if (
				(kinds != null && !kinds.contains(shipped.Kind__c)) ||
				keys.contains(shipped.DeveloperName.toLowerCase()) ||
				String.isBlank(shipped.Body__c)
			) {
				continue;
			}
			Boolean active = !oneActive.contains(shipped.Kind__c) || activeKinds.add(shipped.Kind__c);
			created.add(
				new Document_Template__c(
					Name = shipped.Template_Name__c,
					Kind__c = shipped.Kind__c,
					Body__c = shipped.Body__c,
					Template_Key__c = shipped.DeveloperName,
					Active__c = active
				)
			);
		}
		insertAsSystem(created);
		return created;
	}

	private static List<Document_Template_Default__mdt> shipped() {
		if (shippedOverride != null) {
			return shippedOverride;
		}
		return [
			SELECT DeveloperName, Template_Name__c, Kind__c, Body__c
			FROM Document_Template_Default__mdt
			WITH SYSTEM_MODE
			ORDER BY DeveloperName
			LIMIT 500
		];
	}

	private static void insertAsSystem(List<Document_Template__c> created) {
		if (created.isEmpty()) {
			return;
		}
		Boolean was = systemWrite;
		systemWrite = true;
		try {
			insert as system created;
		} finally {
			systemWrite = was;
		}
	}

	// --------------------------------------------------------------- merging and rendering

	/**
	 * The template body with each known token replaced by its value, in one pass, so a merged
	 * value that happens to look like a token is never merged again. A token with no value is
	 * left exactly as typed, so a typo shows on the proof rather than vanishing from the
	 * document.
	 *
	 * @param values each token's value, already escaped by the caller (Core cannot know which of
	 *        a module's values are markup the module built itself)
	 * @param style `DOUBLE_BRACES` or `SINGLE_BRACES`
	 */
	@NamespaceAccessible
	public static String mergeValues(String body, Map<String, String> values, String style) {
		if (body == null) {
			return null;
		}
		Matcher found = (DOUBLE_BRACES.equals(style) ? DOUBLE_TOKEN : SINGLE_TOKEN).matcher(body);
		List<String> parts = new List<String>();
		Integer copied = 0;
		while (found.find()) {
			String value = values == null ? null : values.get(found.group(1));
			if (value != null) {
				parts.add(body.substring(copied, found.start()));
				parts.add(value);
				copied = found.end();
			}
		}
		parts.add(body.substring(copied));
		return String.join(parts, '');
	}

	/**
	 * A complete HTML document as a PDF, through the Visualforce PDF rendering service called from
	 * plain Apex: the same fonts and multi byte support as a page rendered as PDF, without the
	 * callout limits that cap a batch. Every merged document goes through here, so a different
	 * renderer is one change in one place.
	 */
	@NamespaceAccessible
	public static Blob renderPdf(String html) {
		return Blob.toPdf(html);
	}

	// ------------------------------------------------------------------- the module seam

	/** The kinds every installed module allows one active template of. */
	public static Set<String> oneActiveKinds() {
		Set<String> kinds = new Set<String>();
		for (Object provider : ModuleExtensions.all(DocumentTemplateProvider.class)) {
			kinds.addAll(((DocumentTemplateProvider) provider).oneActiveKinds());
		}
		return kinds;
	}

	/**
	 * Whether the running user may change a template of this kind: the owning module decides.
	 * A kind no installed module owns is BarnCRM configuration, changed with Manage BarnCRM
	 * Settings.
	 */
	public static Boolean canEdit(String kind) {
		for (Object provider : ModuleExtensions.all(DocumentTemplateProvider.class)) {
			DocumentTemplateProvider owner = (DocumentTemplateProvider) provider;
			if (owner.kinds().contains(kind)) {
				return owner.canEdit(kind) == true;
			}
		}
		return BarnCRMPermissions.canManageSettings();
	}

	/** Whether the current save is one this class or its trigger makes itself. */
	public static Boolean isSystemWrite() {
		return systemWrite == true;
	}

	/** Runs the trigger's own deactivating update with the edit check passed. */
	public static void updateAsSystem(List<Document_Template__c> changed) {
		if (changed.isEmpty()) {
			return;
		}
		Boolean was = systemWrite;
		systemWrite = true;
		try {
			update as system changed;
		} finally {
			systemWrite = was;
		}
	}
}

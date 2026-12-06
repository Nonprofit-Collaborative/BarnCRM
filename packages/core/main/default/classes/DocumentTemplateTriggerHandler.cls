/**
 * The two rules every document template keeps, run by the Core trigger dispatcher through the
 * registry row `Document_Template_Rules`, which always runs: it keeps rules rather than doing
 * work for anyone.
 *
 * - Only a person the owning module allows (`DocumentTemplateProvider.canEdit`) creates, edits
 *   or deletes a template of its kind, so holding edit on the one object for one module's
 *   letters never reaches another module's.
 * - For a kind that allows one active template, the last one saved active stays active and
 *   every other of its kind is deactivated after the save.
 */
public with sharing class DocumentTemplateTriggerHandler extends TriggerHandler {
	public DocumentTemplateTriggerHandler() {
		return;
	}

	public override String getName() {
		return 'DocumentTemplateTriggerHandler';
	}

	public override void beforeInsert() {
		refuseWhereNotAllowed(templates(), null);
		keepLastActivePerKind();
	}

	public override void beforeUpdate() {
		refuseWhereNotAllowed(templates(), (Map<Id, Document_Template__c>) oldRecordsById());
		keepLastActivePerKind();
	}

	public override void beforeDelete() {
		refuseWhereNotAllowed((List<Document_Template__c>) oldRecords(), null);
	}

	public override void afterInsert() {
		deactivateOthers();
	}

	public override void afterUpdate() {
		deactivateOthers();
	}

	/** Each kind is asked once per save; a record of a kind the user may not change is refused. */
	private void refuseWhereNotAllowed(List<Document_Template__c> records, Map<Id, Document_Template__c> before) {
		if (DocumentTemplates.isSystemWrite()) {
			return;
		}
		Map<String, Boolean> allowed = new Map<String, Boolean>();
		for (Document_Template__c template : records) {
			Set<String> kinds = new Set<String>{ template.Kind__c };
			if (before != null && before.containsKey(template.Id)) {
				kinds.add(before.get(template.Id).Kind__c);
			}
			for (String kind : kinds) {
				if (!allowed.containsKey(kind)) {
					allowed.put(kind, DocumentTemplates.canEdit(kind));
				}
				if (!allowed.get(kind)) {
					template.addError(BarnHelp.text('Core', 'Core_DocumentTemplate_NoEditPermission'));
					break;
				}
			}
		}
	}

	private void keepLastActivePerKind() {
		Set<String> oneActive = DocumentTemplates.oneActiveKinds();
		if (oneActive.isEmpty()) {
			return;
		}
		Map<String, Document_Template__c> lastByKind = new Map<String, Document_Template__c>();
		for (Document_Template__c template : templates()) {
			if (template.Active__c && oneActive.contains(template.Kind__c)) {
				Document_Template__c earlier = lastByKind.put(template.Kind__c, template);
				if (earlier != null) {
					earlier.Active__c = false;
				}
			}
		}
	}

	/**
	 * System mode: the rule holds whoever saves, the install's package user included, and the
	 * only value written is Active false on a template of a kind the saver just activated.
	 */
	private void deactivateOthers() {
		Set<String> oneActive = DocumentTemplates.oneActiveKinds();
		Set<String> kinds = new Set<String>();
		Set<Id> saved = new Set<Id>();
		for (Document_Template__c template : templates()) {
			saved.add(template.Id);
			if (template.Active__c && oneActive.contains(template.Kind__c)) {
				kinds.add(template.Kind__c);
			}
		}
		if (kinds.isEmpty()) {
			return;
		}
		List<Document_Template__c> others = [
			SELECT Id
			FROM Document_Template__c
			WHERE Active__c = TRUE AND Kind__c IN :kinds AND Id NOT IN :saved
			WITH SYSTEM_MODE
		];
		for (Document_Template__c other : others) {
			other.Active__c = false;
		}
		DocumentTemplates.updateAsSystem(others);
	}

	private List<Document_Template__c> templates() {
		return (List<Document_Template__c>) newRecords();
	}
}

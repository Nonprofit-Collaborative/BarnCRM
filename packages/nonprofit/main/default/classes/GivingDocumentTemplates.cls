/**
 * Fundraising's document template kinds for Core's template store (`DocumentTemplateProvider`):
 * the per gift receipt and the consolidated statement, one active letter of each. A letter is
 * changed by whoever may change BarnCRM settings, as on the Receipts page. Every value merged
 * into a receipt, and every sentence the tax rules require, stays in `ReceiptContentBuilder`.
 *
 * `@NamespaceAccessible`, public, with a public no-argument constructor, because Core builds it
 * by name from the module catalog row.
 */
@NamespaceAccessible
public with sharing class GivingDocumentTemplates implements DocumentTemplateProvider {
	public static final Set<String> KINDS = new Set<String>{
		ReceiptNumberSequence.TYPE_PER_GIFT,
		ReceiptNumberSequence.TYPE_STATEMENT
	};

	@NamespaceAccessible
	public GivingDocumentTemplates() {
		return;
	}

	public Set<String> kinds() {
		return KINDS;
	}

	public Set<String> oneActiveKinds() {
		return KINDS;
	}

	public Boolean canEdit(String kind) {
		return ReceiptTemplateService.canManageTemplates();
	}
}

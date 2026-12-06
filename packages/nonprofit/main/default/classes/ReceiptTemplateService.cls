/**
 * The letters an administrator writes, and the ones the package ships.
 *
 * Every receipt letter is a Core document template (`Document_Template__c`) whose Kind is the
 * receipt type, Per gift or Consolidated statement, and the two letters BarnCRM ships are
 * `Document_Template_Default__mdt` rows that Core copies into it (`DocumentTemplates`). An
 * upgrade updates the metadata and never touches what Maria wrote. Only the storage is Core's:
 * every amount, date and sentence on a receipt is computed here in Fundraising, by
 * `ReceiptContentBuilder`.
 *
 * **Who may reach the copy, and when**:
 *
 * - The Giving post-install script, at install and at every upgrade, which is where a shipped
 *   default is supposed to arrive. There is no running user there and nothing to check.
 * - `Restore the shipped letters` on the Receipts page, after `Manage_BarnCRM_Settings`. It is
 *   the recovery path for an install whose step failed, exactly as the Restore shipped rollups
 *   button is for the rollups.
 * - `activeBodyFor`, when an org is issuing a receipt and has no letter of that kind, after
 *   `Issue_Receipts`. A receipt that fails to generate because a bootstrap step did not run is a
 *   worse outcome than a record created on the issuing path.
 *
 * Editing a letter (`saveBody`, `activate`) checks `Manage_BarnCRM_Settings`, like every other
 * write the settings console makes, and the DML stays in user mode on top of that. The template
 * trigger asks the same question (`GivingDocumentTemplates.canEdit`) of an edit made anywhere
 * else.
 */
public with sharing class ReceiptTemplateService {
	private static final String INSTALL_CONTEXT = 'ReceiptTemplateService.installDefaults';

	public class ReceiptTemplateException extends Exception {
	}

	/**
	 * The body the renderer merges for one receipt type, materializing the shipped default the
	 * first time a type is used so that an organization that has changed nothing still gets a
	 * document rather than an error.
	 *
	 * Read in system mode: the batch needs the letter whether or not the person who scheduled the
	 * run can read the template list.
	 */
	public static String activeBodyFor(String receiptType) {
		Document_Template__c template = DocumentTemplates.activeTemplate(receiptType, true);
		if (template == null) {
			// The only write on the issuing path, and it is authorized by the permission that
			// authorizes the receipt itself. Stated here rather than trusted from the caller,
			// because the writer's doorstep is where it has to be true.
			ReceiptService.requireIssuePermission();
			DocumentTemplates.materializeDefaults(GivingDocumentTemplates.KINDS);
			template = DocumentTemplates.activeTemplate(receiptType, true);
		}
		if (template == null || String.isBlank(template.Body__c)) {
			throw new ReceiptTemplateException(BarnHelp.text('Giving', 'Giving_Receipt_NoActiveTemplate'));
		}
		return template.Body__c;
	}

	/** Every receipt letter the running user can see, by type then name, for the Receipts page. */
	public static List<Document_Template__c> allTemplates() {
		return DocumentTemplates.templates(GivingDocumentTemplates.KINDS, false);
	}

	/**
	 * The console's Restore the shipped letters action: creates any shipped letter this org does
	 * not have, and leaves every letter it does have exactly as it is. Safe to run repeatedly.
	 */
	public static List<Document_Template__c> restoreDefaults() {
		requireManagePermission();
		return DocumentTemplates.materializeDefaults(GivingDocumentTemplates.KINDS);
	}

	/**
	 * The same work, for the post-install script, and it never throws. An
	 * install must not fail because a bootstrap step did, and there is no user to tell: the
	 * failure goes to the Error Log and the Receipts page still offers the button that fixes it.
	 *
	 * @param context the calling script, so the Error Log entry names it
	 * @return the templates created, empty when there were none to create or the step failed
	 */
	public static List<Document_Template__c> installDefaultsDuringInstall(String context) {
		return DocumentTemplates.installDefaultsDuringInstall(String.isBlank(context) ? INSTALL_CONTEXT : context);
	}

	/** Whether the running user may write to the letters, for a screen deciding what to offer. */
	public static Boolean canManageTemplates() {
		if (managePermission == null) {
			managePermission = BarnCRMPermissions.canManageSettings();
		}
		return managePermission;
	}

	/**
	 * One active letter per type. The template trigger deactivates the others of its type in the
	 * same save, so there is never a moment where two are active or none is.
	 */
	public static void activate(Id templateId) {
		requireManagePermission();
		Document_Template__c chosen = DocumentTemplates.template(templateId);
		if (chosen == null || !GivingDocumentTemplates.KINDS.contains(chosen.Kind__c)) {
			throw new ReceiptTemplateException(BarnHelp.text('Giving', 'Giving_Receipt_TemplateNotFound'));
		}
		update as user new List<Document_Template__c>{ new Document_Template__c(Id = templateId, Active__c = true) };
	}

	/** Saves a body an administrator edited. The letter is theirs; the tax sentences are not. */
	public static void saveBody(Id templateId, String body) {
		requireManagePermission();
		if (String.isBlank(body)) {
			throw new ReceiptTemplateException(BarnHelp.text('Giving', 'Giving_Receipt_EmptyTemplate'));
		}
		update as user new List<Document_Template__c>{ new Document_Template__c(Id = templateId, Body__c = body) };
	}

	/**
	 * The draft letter filled in for a sample gift, as the page previews it.
	 *
	 * It goes through the same `ReceiptContentBuilder` path as a real receipt, so the preview
	 * shows the letterhead, the tax sentences and the signature the document will carry. It
	 * writes nothing, consumes no receipt number and creates no file: the gifts exist only in
	 * memory. What comes back is the inside of the document's body, because the page shows it
	 * as formatted text rather than as a page of its own.
	 */
	public static String preview(String receiptType, String body) {
		requireManagePermission();
		if (String.isBlank(body)) {
			throw new ReceiptTemplateException(BarnHelp.text('Giving', 'Giving_Receipt_EmptyTemplate'));
		}
		Date today = Date.today();
		String donor = Label.Giving_Receipt_PreviewDonor;
		String sampleNumber = Label.Giving_Receipt_PreviewNumber;
		String html;
		if (ReceiptNumberSequence.TYPE_STATEMENT.equals(receiptType)) {
			html = ReceiptContentBuilder.forStatement(
				donor,
				new List<Gift__c>{ sampleGift(100, today), sampleGift(250, today) },
				sampleNumber,
				today.year(),
				today,
				body
			);
		} else {
			html = ReceiptContentBuilder.forGift(sampleGift(100, today), donor, sampleNumber, today, body);
		}
		return html.substringAfter('<body>').substringBeforeLast('</body>');
	}

	// ----------------------------------------------------------------------- internals

	/** A cash gift with nothing given in return, held in memory only. */
	private static Gift__c sampleGift(Decimal amount, Date giftDate) {
		return new Gift__c(Amount__c = amount, Gift_Date__c = giftDate, Type__c = 'Cash', Status__c = 'Received');
	}

	/**
	 * Read once per transaction: the answer cannot change inside one.
	 *
	 * Visible to tests for the reason `ReceiptService.issuePermission` is: a custom permission
	 * cannot be granted to the user a test runs as without assigning a permission set, which would
	 * make every template test a test of permission set assignment.
	 */
	@TestVisible
	private static Boolean managePermission = null;

	private static void requireManagePermission() {
		if (!canManageTemplates()) {
			throw new ReceiptTemplateException(BarnHelp.text('Giving', 'Giving_Receipt_NoTemplatePermission'));
		}
	}
}

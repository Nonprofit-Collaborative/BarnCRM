/**
 * What the BarnCRM Volunteers module does at install and at every upgrade.
 *
 * Each step is safe to run twice and none can abort an install, since every failure is written
 * to the Error Log instead:
 *
 * 1. Create the switch rows of the Automation page for the module's own automations.
 * 2. Create the Rollup Definitions the module ships, as Giving does:
 * the Rollup Builder module's `RollupService` materializes every shipped
 *    `Rollup_Definition_Default__mdt` row whose objects exist, and leaves one already here as the
 *    administrator left it. Core and Rollup Builder install first, before the Volunteers objects
 *    exist, so this is the first moment the rows can be created.
 * 3. Queue the job that gives the installer the Volunteers Admin permission set. Queued because
 *    a permission set assignment is a setup object write, and this transaction has already
 *    written ordinary records (mixed DML).
 * 4. Give the Volunteers sets to BarnCRM's roles (`ModuleAccessSyncs`), queued for the same
 *    reason. The installer's job runs it after its own grant, so the two never insert the
 *    installer's Volunteers Admin at the same moment; with no installer it is queued alone.
 *
 * 5. Add the module's shipped import templates (the volunteer hours template) beside the
 *    templates the org already has, through Core's `materializeDefaultsDuringInstall`, because
 *    Core installs first and cannot see a module's templates. Only the row for the org's
 *    people is added, and none unless Volunteer Hours is in the org.
 * 6. Copy the shipped document templates the org does not have, the letter templates among
 *    them (Core's `DocumentTemplates.installDefaultsDuringInstall`), never changing one it has.
 *
 * The steps are `runSetup`, which also adds the module to Core's setup marker and is what
 * Finish Setup runs for a module copied into an org by hand (FS1, `ModuleSetups`).
 */
@NamespaceAccessible
public with sharing class VolunteersPostInstall implements InstallHandler, ModuleSetup {
	/** The module's key in the module catalog and the setup marker. */
	public static final String MODULE_KEY = 'Volunteers';
	private static final String SWITCH_CONTEXT = 'VolunteersPostInstall.ensureAutomationSwitches';
	private static final String IMPORT_CONTEXT = 'VolunteersPostInstall.ensureImportTemplates';
	private static final String LETTER_CONTEXT = 'VolunteersPostInstall.installDocumentTemplates';
	@TestVisible
	private static final String ROLLUP_CONTEXT = 'VolunteersPostInstall.ensureRollupDefaults';

	/**
	 * Called by the platform after the module is installed or upgraded.
	 *
	 * @param context what the platform knows about this install
	 */
	public void onInstall(InstallContext context) {
		if (context == null) {
			return;
		}
		runSetup(context.installerId());
	}

	/** Built by name from Core (`ModuleSetups`) for Finish Setup, so it needs a public constructor. */
	@NamespaceAccessible
	public VolunteersPostInstall() {
		// Nothing to set up: every step runs in runSetup.
	}

	/**
	 * The install's steps (see the class comment), with the given person standing in for the
	 * installer, then the module's key added to the setup marker. Never throws.
	 *
	 * @param installerId the person to give Volunteers Admin, or null for nobody
	 */
	public void runSetup(Id installerId) {
		// Each entry point records its own failures and returns, so nothing here throws.
		AutomationControl.ensureDefaultsDuringInstall(SWITCH_CONTEXT);
		ImportTemplateService.materializeDefaultsDuringInstall(IMPORT_CONTEXT);
		// Copies only, and records its own failures: it comes before anything is queued.
		DocumentTemplates.installDefaultsDuringInstall(LETTER_CONTEXT);
		RollupService.ensureDefaultsDuringInstall(ROLLUP_CONTEXT);
		ModuleSetups.markRan(MODULE_KEY);
		ModuleAccessSyncs.setUp(MODULE_KEY, installerId);
	}
}

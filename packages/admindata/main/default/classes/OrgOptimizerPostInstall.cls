/**
 * What the BarnCRM Admin and Data Management package does at install and at every upgrade:
 * the Org Optimizer area's setup below, then each other area's own (`ReportingPostInstall`,
 * `AddressVerificationPostInstall`, `MigrationPostInstall`), since a package has one
 * post-install script and each area keeps its own catalog row and setup class.
 *
 * Each step is safe to run twice and none can abort an install, since every failure is written
 * to the Error Log instead. The Org Optimizer area's steps:
 *
 * 1. Mark the area's setup as run (`ModuleSetups`).
 * 2. Queue the job that gives the installer and every BarnCRM Admin holder Org Optimizer Admin,
 *    and every Staff, Read Only, Find and Export, Bulk Update and Bulk Delete holder Org
 *    Optimizer (`ModuleAccessSyncs`; a permission set assignment is a setup object write).
 *
 * Nothing else changes: the area's settings are fields of BarnCRM Settings.
 */
@NamespaceAccessible
public with sharing class OrgOptimizerPostInstall implements InstallHandler, ModuleSetup {
	public static final String MODULE_KEY = 'OrgOptimizer';

	/** Called by the platform after the package is installed or upgraded: every area's setup. */
	public void onInstall(InstallContext context) {
		if (context == null) {
			return;
		}
		Id installerId = context.installerId();
		runSetup(installerId);
		new ReportingPostInstall().runSetup(installerId);
		new AddressVerificationPostInstall().runSetup(installerId);
		new MigrationPostInstall().runSetup(installerId);
	}

	/** Built by name from Core (`ModuleSetups`) for Finish Setup, so it needs a public constructor. */
	@NamespaceAccessible
	public OrgOptimizerPostInstall() {
		// Nothing to set up: every step runs in runSetup.
	}

	/**
	 * The install's steps, with the given person standing in for the installer, then the
	 * package's key added to the setup marker. Never throws.
	 */
	public void runSetup(Id installerId) {
		ModuleSetups.markRan(MODULE_KEY);
		ModuleAccessSyncs.setUp(MODULE_KEY, installerId);
	}
}

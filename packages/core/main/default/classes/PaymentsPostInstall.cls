/**
 * What Payments sets up at every Core install and upgrade while its switch is on and shown
 * (`CorePostInstall`; a module that charges installed later brings its sets with its own access
 * sync, `ModuleAccessSyncs.setUp`).
 *
 * Each step is safe to run twice and none can abort an install, since every failure is written
 * to the Error Log instead:
 *
 * 1. Queue the job that gives the installer Payments Admin (a permission set assignment is a
 *    setup object write).
 * 2. Give the Payments sets to BarnCRM's roles (`ModuleAccessSyncs`), queued for the same reason.
 *
 * Nothing is scheduled and no key is shipped: processing is scheduled from Org Checkup, the
 * secrets are entered on the processor's External Credential in Setup and Check Connection on
 * Payments Setup connects it, so a fresh install takes no payment.
 */
public with sharing class PaymentsPostInstall implements ModuleSetup {
	public static final String MODULE_KEY = 'Payments';

	/** Built by `CorePostInstall`, so it needs a public constructor. */
	public PaymentsPostInstall() {
		// Nothing to set up: every step runs in runSetup.
	}

	/** The install's steps for the given installer (null for nobody), then the setup marker. */
	public void runSetup(Id installerId) {
		ModuleSetups.markRan(MODULE_KEY);
		ModuleAccessSyncs.setUp(MODULE_KEY, installerId);
	}
}

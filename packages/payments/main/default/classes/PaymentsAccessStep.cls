/**
 * Payments' own step after each pass of Core's access sync: the Payments
 * Viewers group is made again when it is missing, and every payment shared with it (`PaymentsSharing`). Registered in the Payments catalog row as `ModuleAccessStep:
 * PaymentsAccessStep`; Core builds it by name, so it needs a public constructor.
 */
@NamespaceAccessible
public with sharing class PaymentsAccessStep implements ModuleAccessStep {
	@NamespaceAccessible
	public PaymentsAccessStep() {
		// Built by name from Core (ModuleExtensions).
	}

	public void afterSync() {
		PaymentsSharing.repair();
		// Keeps All Internal Users out of the group under Only people I choose; never puts them back.
		PaymentsSharing.applyPreset(false);
	}
}

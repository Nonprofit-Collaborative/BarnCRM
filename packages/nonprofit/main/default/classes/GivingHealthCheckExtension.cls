/**
 * The class Core finds by name (in the module catalog's `Extensions__c`) and calls to add
 * Fundraising's findings to the one Health Check report.
 *
 * `@NamespaceAccessible` for the same reason `GiftImportProcessor` is: Core resolves it with
 * `Type.forName`, so it must be a public type with a public no-argument
 * constructor. The class itself does nothing but hand off to `HealthCheckGivingChecks`, which
 * is where the actual questions and their answers live, to `GiftMirrorHealthChecks` for the
 * stalled gift mirror runs, and to `NpcHouseholdHealthCheck` for Nonprofit Cloud household drift.
 */
@NamespaceAccessible
public with sharing class GivingHealthCheckExtension implements HealthCheckExtension {
	@NamespaceAccessible
	public GivingHealthCheckExtension() {
		return;
	}

	public List<HealthCheckService.Finding> findings() {
		List<HealthCheckService.Finding> found = HealthCheckGivingChecks.findings();
		found.addAll(GiftMirrorHealthChecks.findings());
		found.addAll(NpcHouseholdHealthCheck.findings());
		return found;
	}
}

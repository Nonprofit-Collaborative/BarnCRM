/**
 * The Org Optimizer page's two tile badges: the unread Error Log count and the last Org Checkup
 * run. Both are Core's (`ErrorLogController.tile`, `HealthCheckLastRun.read`), reached from here
 * since a component may call only Apex in its own package. Org Checkup itself is on Core's Org
 * Checkup tab, which the page opens.
 */
public with sharing class OrgOptimizerPageController {
	/** Injected by the tests: a read that fails, to prove the badge gets a plain message. */
	@TestVisible
	private static Exception readFault;

	/** The Error Log tile: the unread count the Errors badge shows. */
	@AuraEnabled(cacheable=true)
	public static ErrorLogController.ErrorLogTileView getErrorLogTile(Integer rowCount) {
		return ErrorLogController.tile(rowCount);
	}

	/** When Org Checkup last ran in full and its counts, without running it. */
	@AuraEnabled
	public static HealthCheckLastRun.Summary getLastRun() {
		try {
			if (readFault != null) {
				throw readFault;
			}
			return HealthCheckLastRun.read();
		} catch (Exception e) {
			throw UserErrors.wrap(
				e,
				false,
				System.Label.Core_HealthCheck_Title,
				BarnHelp.text('Core', 'Core_HealthCheck_LoadFailed')
			);
		}
	}
}

/**
 * Finds the Health Check extensions dependent packages installed, or answers that there are
 * none, which is the ordinary case in an org without Giving or Mirror (amended by feature X-01 for Mirror's).
 *
 * Each module registers its class in its catalog row (`ModuleExtensions`): the Rollup Builder
 * module's rollup checks, Fundraising's (and its nightly gift mirror
 * runs), Volunteers', Programs', Funders', Events'
 * public page checks, Forms' public form checks, Address
 * Verification's, Payments', Mirror's household drift report and
 * BarnCRM Connector's connections. A class that cannot be built, or does not
 * implement the interface, is treated as absent and logged, because a health report must not
 * fail over a module it can do without.
 */
@NamespaceAccessible
public with sharing class HealthCheckExtensions {
	/**
	 * Every installed extension, keyed by the name a failure of it is reported under (the
	 * module's catalog name in lower case: `giving_extension`, `mirror_extension`), so one that
	 * throws never hides another's. Each is built once per transaction.
	 */
	@NamespaceAccessible
	public static Map<String, HealthCheckExtension> findAll() {
		Map<String, HealthCheckExtension> byKey = new Map<String, HealthCheckExtension>();
		Map<String, Object> byModule = ModuleExtensions.byModule(HealthCheckExtension.class);
		for (String module : byModule.keySet()) {
			byKey.put(module.toLowerCase() + '_extension', (HealthCheckExtension) byModule.get(module));
		}
		return byKey;
	}

	/**
	 * The installed extensions that also offer fixes (`HealthCheckFixExtension`), in the order
	 * `findAll` lists them. Core asks these only for a fix key none of its own fixes has.
	 */
	public static List<HealthCheckFixExtension> fixExtensions() {
		List<HealthCheckFixExtension> fixers = new List<HealthCheckFixExtension>();
		for (HealthCheckExtension extension : findAll().values()) {
			if (extension instanceof HealthCheckFixExtension) {
				fixers.add((HealthCheckFixExtension) extension);
			}
		}
		return fixers;
	}
}

/**
 * Finds the data protection extensions dependent packages installed, and gathers the objects
 * they protect. An org
 * without Giving has none, and nothing is missing: Core's own bookkeeping is listed in
 * `DataProtectedFields`.
 *
 * Each module registers its class in its catalog row (`ModuleExtensions`). A class that cannot
 * be built, does not implement the interface, or throws is logged and left out, so a broken
 * module never stops an import; its objects are then protected only by the checks that do not
 * depend on it (custom settings, metadata, the user's own access).
 */
@NamespaceAccessible
public with sharing class DataProtectionExtensions {
	/** Every protected object, gathered once per transaction. */
	private static Set<Schema.SObjectType> gathered;

	/** The objects every installed extension protects. */
	@NamespaceAccessible
	public static Set<Schema.SObjectType> protectedObjects() {
		if (gathered == null) {
			gathered = new Set<Schema.SObjectType>();
			for (Object extension : ModuleExtensions.all(DataProtectionExtension.class)) {
				try {
					Set<Schema.SObjectType> objects = ((DataProtectionExtension) extension).protectedObjects();
					if (objects != null) {
						gathered.addAll(objects);
					}
				} catch (Exception failed) {
					ErrorLogger.log(failed, 'DataProtectionExtensions.protectedObjects');
				}
			}
			gathered.remove(null);
		}
		return gathered;
	}

	/** Clears what was gathered, for a test that changes the extensions mid-transaction. */
	@TestVisible
	private static void reset() {
		gathered = null;
	}
}

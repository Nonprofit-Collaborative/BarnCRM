/**
 * The org-wide BarnCRM settings a test starts from. Settings saved in the org are visible to
 * tests, so an org that already worked through Getting Started (checklist progress, switches)
 * would change the result of any test that assumes a new install. These helpers put those
 * values back to a never-set-up org inside the test; the change rolls back with the test.
 * Call them inside `System.runAs(TestUsers.admin())`.
 */
@NamespaceAccessible
@IsTest
public class TestSettings {
	/** An org that never recorded checklist progress, so Turn On BarnCRM is not done. */
	public static void neverSetUp() {
		SettingsService.saveBookkeeping(new Map<String, Object>{ 'Setup_Steps_Completed__c' => '' });
	}

	/**
	 * A new install: never set up, with every Turn on switch of FeatureSwitchService off, the
	 * two that ship on (Rollup Builder, Payments) included.
	 */
	@NamespaceAccessible
	public static void newInstall() {
		neverSetUp();
		onlySwitchOn(null);
	}

	/**
	 * Saves the named FeatureSwitchService switch on and every other one off, below the
	 * console's save, so no automation switch changes with it. Null leaves every switch off.
	 */
	public static void onlySwitchOn(String key) {
		Map<String, Object> values = new Map<String, Object>();
		for (FeatureSwitchService.Item item : FeatureSwitchService.all()) {
			values.put(item.settingKey, key != null && item.key.equalsIgnoreCase(key));
		}
		SettingsService.saveBookkeeping(values);
	}
}

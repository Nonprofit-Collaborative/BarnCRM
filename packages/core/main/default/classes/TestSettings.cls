/**
 * The org-wide BarnCRM settings a test starts from. Hierarchy custom settings saved in the org
 * are visible to tests, so an org that already finished first-run setup (an edition, checklist
 * progress) would change the result of any test that assumes a new install. These helpers put
 * those fields back to a never-set-up org inside the test; the change rolls back with the test.
 * Call them inside `System.runAs(TestUsers.admin())`.
 */
@NamespaceAccessible
@IsTest
public class TestSettings {
	/** An org that never saved an edition or checklist progress. */
	public static void neverSetUp() {
		SettingsService.saveSystemValue('Suite__c', null);
		SettingsService.saveBookkeeping(new Map<String, Object>{ 'Setup_Steps_Completed__c' => '' });
	}

	/** A new install: never set up, with every Turn on switch of FeatureSwitchService off. */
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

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

	/** The six parts of the organization's address, as settings keys. */
	public static final List<String> ADDRESS_KEYS = new List<String>{
		'Organization_Street__c',
		'Organization_Street_2__c',
		'Organization_City__c',
		'Organization_State__c',
		'Organization_Postal_Code__c',
		'Organization_Country__c'
	};

	/**
	 * Defines the address parts as text settings of the Organization section, in memory: a test
	 * about the address then does not depend on the setting rows deployed.
	 */
	public static void stubAddressDefinitions() {
		List<Setting_Definition__mdt> rows = new List<Setting_Definition__mdt>();
		for (String key : ADDRESS_KEYS) {
			rows.add(
				new Setting_Definition__mdt(
					DeveloperName = key.removeEnd('__c'),
					MasterLabel = key,
					Setting_Key__c = key,
					Section__c = SettingSections.ORGANIZATION,
					Module__c = 'Core',
					Data_Type__c = 'Text'
				)
			);
		}
		SettingDefinitionSelector.stubbedRows = rows;
	}
}

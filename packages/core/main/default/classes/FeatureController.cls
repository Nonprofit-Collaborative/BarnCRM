/**
 * The Core switches as Getting Started lists them (those shown, `FeatureSwitchService.isShown`),
 * with their names, descriptions and state, and whether a tool is on, for the tool pages that
 * show an "off" panel until an administrator turns the tool on in BarnCRM Settings.
 */
public with sharing class FeatureController {
	private static final String ERROR_CONTEXT = 'FeatureController';

	/** One switch as Getting Started shows it. */
	public class FeatureRow {
		@AuraEnabled
		public String key;
		@AuraEnabled
		public String name;
		@AuraEnabled
		public String description;
		@AuraEnabled
		public Boolean isOn;
		/** Why the switch cannot be turned on now, or null. */
		@AuraEnabled
		public String blockedReason;
	}

	/**
	 * Whether the tool or feature with this key is on, for its page. Not cacheable: it changes
	 * the moment an administrator saves the switch.
	 */
	@AuraEnabled
	public static Boolean isOn(String key) {
		try {
			return FeatureSwitchService.isOn(key);
		} catch (Exception e) {
			ErrorLogger.log(e, ERROR_CONTEXT);
			throw UserErrors.message(BarnHelp.text('Core', 'Core_Feature_LoadError'));
		}
	}

	/** Every switch shown, in the order Getting Started lists them, with its state. */
	public static List<FeatureRow> rows() {
		List<FeatureRow> rows = new List<FeatureRow>();
		for (FeatureSwitchService.Item item : FeatureSwitchService.shown()) {
			FeatureRow row = new FeatureRow();
			row.key = item.key;
			row.name = nameOf(item.key);
			row.description = descriptionOf(item.key);
			row.isOn = FeatureSwitchService.isOn(item.key);
			row.blockedReason = FeatureSwitchService.blockedReason(item.key);
			rows.add(row);
		}
		return rows;
	}

	/** The switch's name as Getting Started and the tool's off panel show it. */
	public static String nameOf(String key) {
		switch on key {
			when 'DataManager' {
				return System.Label.Core_DataManager_Title;
			}
			when 'DuplicateReview' {
				return System.Label.Core_DuplicateMatching_Title;
			}
			when 'HouseholdUpkeep' {
				return System.Label.Core_SettingsGroup_Households;
			}
			when 'Addresses' {
				return System.Label.Core_Feature_Addresses_Name;
			}
			when 'Relationships' {
				return System.Label.Core_Feature_Relationships_Name;
			}
			when 'Affiliations' {
				return System.Label.Core_Feature_Affiliations_Name;
			}
			when 'PreferredEmail' {
				return System.Label.Core_Feature_PreferredEmail_Name;
			}
			when 'GovernanceHub' {
				return System.Label.Core_Feature_GovernanceHub_Name;
			}
			when 'RollupBuilder' {
				return System.Label.Core_SettingsGroup_RollupBuilder;
			}
			when 'Payments' {
				return System.Label.Core_Feature_Payments_Name;
			}
			when else {
				return key;
			}
		}
	}

	private static String descriptionOf(String key) {
		switch on key {
			when 'DataManager' {
				return BarnHelp.text('Core', 'Core_Feature_DataManager_Description');
			}
			when 'DuplicateReview' {
				return BarnHelp.text('Core', 'Core_Feature_DuplicateReview_Description');
			}
			when 'HouseholdUpkeep' {
				return BarnHelp.text('Core', 'Core_Feature_HouseholdUpkeep_Description');
			}
			when 'Addresses' {
				return BarnHelp.text('Core', 'Core_Feature_Addresses_Description');
			}
			when 'Relationships' {
				return BarnHelp.text('Core', 'Core_Feature_Relationships_Description');
			}
			when 'Affiliations' {
				return BarnHelp.text('Core', 'Core_Feature_Affiliations_Description');
			}
			when 'PreferredEmail' {
				return BarnHelp.text('Core', 'Core_Feature_PreferredEmail_Description');
			}
			when 'GovernanceHub' {
				return BarnHelp.text('Core', 'Core_Feature_GovernanceHub_Description');
			}
			when 'RollupBuilder' {
				return BarnHelp.text('Core', 'Core_Feature_RollupBuilder_Description');
			}
			when 'Payments' {
				return BarnHelp.text('Core', 'Core_Feature_Payments_Description');
			}
			when else {
				return null;
			}
		}
	}
}

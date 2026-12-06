/**
 * The Governance Hub settings as its code reads them, through
 * Core's `ModuleSettings` by Setting Definition name. A setting never saved reads its
 * shipped default, and a blank or out of range number reads as the default too, the range being
 * its Setting Definition's.
 */
public with sharing class CorporateHubSettings {
	/** Whether the nightly run sends reminders. Ships on. */
	public static Boolean remindersEnabled() {
		return ModuleSettings.flag('CorporateHub_Reminders_Enabled');
	}

	/** Days ahead an owner is reminded, where a record has no Reminder Days of its own. */
	public static Integer reminderDays() {
		return ModuleSettings.integerValue('CorporateHub_Reminder_Days');
	}

	/** Whether the data protection (GDPR) lists, section and reminders show. Ships off. */
	public static Boolean dataProtectionEnabled() {
		return ModuleSettings.flag('CorporateHub_Data_Protection_Enabled');
	}

	/** Days a person has to acknowledge a policy. */
	public static Integer acknowledgmentDays() {
		return ModuleSettings.integerValue('CorporateHub_Acknowledgment_Days');
	}
}

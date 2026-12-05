/**
 * Organization test data for Core and every module. Core ships no Organization
 * record type, so a test never names one: it asks here for the record type the org uses for
 * organizations, which is what `AccountKinds` detects in the test context (null for No record
 * type, which saves an account with none).
 *
 * A test must pass on any org shape, whatever record types and access the org was left with.
 * Detection weighs the org's active record types, not the running user's access, and BarnCRM's
 * permission sets give no Account record type, so in an org that kept a record type the test
 * user's profile does not give (a gate org upgraded from a version that shipped Organization,
 * say) the detected one cannot be saved. `useRecordTypeTheUserCanUse` then stores, for this
 * test only, the first record type the user can use, or No record type when they can use none.
 */
@IsTest
@NamespaceAccessible
public class AccountKindsTestData {
	/** The record type new organizations get, or null for No record type. */
	@NamespaceAccessible
	public static Id organizationRecordTypeId() {
		useRecordTypeTheUserCanUse();
		return AccountKinds.organizationRecordTypeId();
	}

	/**
	 * An unsaved organization with this name, of the organization record type. With No record
	 * type the field is left unset rather than set to null: a system mode insert refuses an
	 * explicit null record type for a user whose profile gives only the master one.
	 */
	@NamespaceAccessible
	public static Account organization(String name) {
		Account organization = new Account(Name = name);
		Id recordTypeId = organizationRecordTypeId();
		if (recordTypeId != null) {
			organization.RecordTypeId = recordTypeId;
		}
		return organization;
	}

	/**
	 * Makes the record type for organizations one the running user can use, for tests whose
	 * organizations the product creates (import, sample data). Call it as the user the tests run
	 * as (inside `System.runAs`), before anything that creates an organization: a class's static
	 * block runs as the deploying user, whose profile may give a record type the test user's
	 * does not, so a call there alone is not enough. Stores nothing when the record type in
	 * force is already usable, so on most orgs it changes nothing. The value lasts one
	 * transaction (the settings store), so a test method that creates organizations calls it too.
	 */
	@NamespaceAccessible
	public static void useRecordTypeTheUserCanUse() {
		if (AccountKinds.organizationRecordTypeUsable()) {
			return;
		}
		String usable = AccountKinds.NO_RECORD_TYPE;
		for (Schema.RecordTypeInfo info : AccountKinds.candidateRecordTypes()) {
			if (info.isAvailable()) {
				usable = info.getDeveloperName();
				break;
			}
		}
		// Put in the store as if deployed: the Settings save refuses No record type where a
		// candidate exists, which is exactly the org this test may be running in.
		SettingsService.setForTest('Organization_Record_Type__c', usable);
	}
}

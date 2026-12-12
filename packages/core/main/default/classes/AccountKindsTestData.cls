/**
 * Organization test data for Core and every module. A test never names the record type for
 * organizations: it asks here for the one the org uses, which is what `AccountKinds` resolves
 * in the test context (an org's own, Core's own Organization (`BarnCRM_Organization`) where the org has none,
 * or null for No record type, which saves an account with none).
 *
 * A test must pass on any org shape, whatever record types and access the org was left with.
 * Detection weighs the org's active record types, not the running user's access, and BarnCRM's
 * roles give only Core's own Organization record type, so in an org with a record type of its
 * own that the test user's profile does not give, the detected one cannot be saved.
 * `useRecordTypeTheUserCanUse` then stores, for this test only, the first candidate the user
 * can use, else Core's own record type when they can use it, else No record type.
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
	 * does not, so a call there alone is not enough. Stores nothing when a record type in force
	 * is already usable, so on most orgs it changes nothing. No record type is kept only while
	 * the user can use no other record type for organizations: the platform refuses the master
	 * record type Id for a user who can use another one. The value lasts one transaction (the
	 * settings store), so a test method that creates organizations calls it too.
	 *
	 * Core's own record type, while it is active and this user can use it, is put in force before
	 * anything else: every BarnCRM role gives it, so the test users a test later runs as can
	 * create organizations under it too, even when this call runs as the deploying user (an org
	 * whose own Business Account record type only the administrator's profile gives). It is put
	 * in force too for a user who can use no Account record type at all: such a user holds no
	 * BarnCRM role, so it is the deploying user of an org that gave its profile none (the
	 * package build org), never a test user. No record type would work for that user alone, and
	 * the platform refuses it for every test user.
	 *
	 * No record type this call put in force for an earlier user is undone before it decides
	 * again: the overrides that make No record type work hide Core's own record type, so the
	 * call inside `System.runAs` could otherwise never see that its user can use it.
	 */
	@NamespaceAccessible
	public static void useRecordTypeTheUserCanUse() {
		if (noRecordTypeForced) {
			AccountKinds.reset();
			noRecordTypeForced = false;
		}
		Schema.RecordTypeInfo shipped = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
			.get(AccountKinds.SHIPPED_RECORD_TYPE);
		Boolean shippedActive = AccountKinds.shippedActiveOverride != false && shipped != null && shipped.isActive();
		if (shippedActive && (shipped.isAvailable() || !canUseAnAccountRecordType())) {
			if (!AccountKinds.SHIPPED_RECORD_TYPE.equalsIgnoreCase(AccountKinds.organizationRecordTypeName())) {
				SettingsService.setForTest('Organization_Record_Type__c', AccountKinds.SHIPPED_RECORD_TYPE);
			}
			return;
		}
		Boolean none = AccountKinds.NO_RECORD_TYPE.equalsIgnoreCase(AccountKinds.organizationRecordTypeName());
		if (!none && AccountKinds.organizationRecordTypeUsable()) {
			return;
		}
		String usable = AccountKinds.NO_RECORD_TYPE;
		for (Schema.RecordTypeInfo info : AccountKinds.candidateRecordTypes()) {
			if (info.isAvailable()) {
				usable = info.getDeveloperName();
				break;
			}
		}
		if (usable == AccountKinds.NO_RECORD_TYPE) {
			// The user can use no other record type, so No record type works for them; it is put
			// in force even where the org has record types this user cannot use.
			if (!none) {
				useNoRecordType();
				noRecordTypeForced = true;
			}
			return;
		}
		// Put in the store as if deployed, for this test only.
		SettingsService.setForTest('Organization_Record_Type__c', usable);
	}

	/** Whether useRecordTypeTheUserCanUse put No record type in force, so its next call undoes it. */
	private static Boolean noRecordTypeForced = false;

	/** Whether the running user can use any active Account record type other than the master. */
	private static Boolean canUseAnAccountRecordType() {
		for (Schema.RecordTypeInfo info : Schema.SObjectType.Account.getRecordTypeInfos()) {
			if (!info.isMaster() && info.isActive() && info.isAvailable()) {
				return true;
			}
		}
		return false;
	}

	/**
	 * Puts No record type in force for this test, whatever the org's shape: no candidate, and
	 * Core's own record type read as deactivated, the one shape where it works.
	 */
	@NamespaceAccessible
	public static void useNoRecordType() {
		AccountKinds.reset();
		AccountKinds.candidatesOverride = new List<AccountKinds.Candidate>();
		AccountKinds.shippedActiveOverride = false;
		SettingsService.setForTest('Organization_Record_Type__c', AccountKinds.NO_RECORD_TYPE);
	}
}

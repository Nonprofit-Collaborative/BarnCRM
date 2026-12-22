/**
 * The person a test runs as, so that no test depends on what the user running the tests
 * happens to hold.
 *
 * From API version 67.0 a query or DML statement with no access mode runs in user mode, in
 * test classes too. A test that runs as whoever deploys or runs it therefore passes only when
 * that person was given the BarnCRM permission sets first. The org test gate gives the
 * running user none, and a check-only deploy, a subscriber org or a different administrator
 * may not have them either, and every such
 * test fails with "fields being inaccessible", "No such column" or "You need the Manage
 * BarnCRM Settings permission". So a test that touches BarnCRM data or code runs inside
 * `System.runAs(TestUsers.admin())`, or the module's equivalent, and gets the access it needs
 * from the packaged permission sets assigned here (docs/contributor-guide/ci.md, "Tests run
 * as a user they create").
 *
 * The user is on Minimum Access - Salesforce (`testProfileId`), never the running user's
 * profile. In a customer org that installed the managed packages for admins only,
 * the System Administrator profile holds every BarnCRM custom permission (Manage BarnCRM
 * Settings, Erase People, Bulk Delete Records), so a test user on it would be a BarnCRM admin
 * whatever sets it holds. And a packaged permission set keeps only access to BarnCRM's own
 * components: Salesforce drops its standard object, standard field and user permissions. So
 * every builder here also gives the user, from a permission set built in the test, the
 * standard access the source permission sets it holds declare (`StandardAccessNeeds`, kept
 * equal to the XML by scripts/ci/check-test-standard-access.py), and a test passes the same
 * way in a source org and in a customer org. A test that needs standard access no BarnCRM set
 * declares (tasks, opportunities, Customize Application) builds it with `grantAccess`. A test
 * that has something to prove about least privilege builds its own user with
 * `TestDataFactory.createUser`, on the Standard User profile.
 *
 * One user per set of permission set names per transaction: the first call creates it, later
 * calls in the same test hand back the same user, and a user created in `@TestSetup` is found
 * again by every test method in the class.
 *
 * Public and namespace accessible, never global, so a module package's tests can
 * call it. Test only.
 */
@IsTest
@NamespaceAccessible
public class TestUsers {
	/** The permission set an installing administrator gets for Core. */
	@NamespaceAccessible
	public static final String CORE_ADMIN = 'BarnCRM_Admin';

	/**
	 * The admin permission set of each module Core calls into by name, as SampleDataModules
	 * names their sample data classes. Named as strings: Core cannot depend on a module.
	 */
	private static final List<String> MODULE_ADMINS = new List<String>{
		'Rollup_Builder_Admin',
		'Fundraising_Admin',
		'Volunteers_Admin',
		'Programs_Admin',
		'Logic_Model_Builder_Admin',
		'Grants_Admin',
		'Form_Builder_Admin',
		'Events_Admin',
		'Portal_Builder_Admin',
		'Governance_Hub_Admin',
		'Payments_Admin',
		'Grantmaking_Admin',
		'Memberships_Admin',
		'Projects_Admin',
		'Integration_Builder_Admin',
		'Advanced_Reporting_Admin'
	};

	/**
	 * The admin sets of the tools a module depends on, which its admins hold too: Giving
	 * reads Rollup Builder's definitions, so a Giving admin in a test holds Rollup Builder
	 * Admin, as an installing administrator does.
	 */
	private static final Map<String, List<String>> REQUIRED_ADMINS = new Map<String, List<String>>{
		'Fundraising_Admin' => new List<String>{ 'Rollup_Builder_Admin' }
	};

	private static final String DOMAIN = '@barncrm.example.invalid';
	private static final String PREFIX = 'barn-test.';

	private static Map<String, User> usersByKey = new Map<String, User>();
	private static Id cachedStandardProfileId;

	/**
	 * A user holding BarnCRM Admin: the access Core's tests need, given to the test user
	 * rather than expected of whoever runs the tests.
	 *
	 * @return the test user, created on first use in this transaction
	 */
	@NamespaceAccessible
	public static User admin() {
		return withPermissionSets(new List<String>{ CORE_ADMIN });
	}

	/**
	 * A user holding BarnCRM Admin and one module permission set, for a module package's tests,
	 * for example `TestUsers.adminWith('Fundraising_Admin')`, with the admin sets of the modules that
	 * module depends on (`REQUIRED_ADMINS`).
	 *
	 * @param modulePermissionSet the bare API name of the module's permission set
	 * @return the test user, created on first use in this transaction
	 */
	@NamespaceAccessible
	public static User adminWith(String modulePermissionSet) {
		List<String> names = new List<String>{ CORE_ADMIN, modulePermissionSet };
		if (REQUIRED_ADMINS.containsKey(modulePermissionSet)) {
			names.addAll(REQUIRED_ADMINS.get(modulePermissionSet));
		}
		return withPermissionSets(names);
	}

	/**
	 * A user holding BarnCRM Admin and the admin permission set of every module installed in
	 * this org, for a Core test whose code calls into whichever modules are there (the sample
	 * data loader counts and removes each module's records in user mode). In an org with Core
	 * alone it is `admin()`.
	 *
	 * @return the test user, created on first use in this transaction
	 */
	@NamespaceAccessible
	public static User adminWithInstalledModules() {
		List<String> names = new List<String>{ CORE_ADMIN };
		for (PermissionSet installed : [
			SELECT Name
			FROM PermissionSet
			WHERE Name IN :MODULE_ADMINS AND IsOwnedByProfile = FALSE
			WITH SYSTEM_MODE
		]) {
			names.add(installed.Name);
		}
		return withPermissionSets(names);
	}

	/**
	 * A user holding exactly the packaged permission sets named here, by their bare API name
	 * (never namespace qualified: a packaged permission set keeps its bare Name and carries the
	 * namespace in NamespacePrefix).
	 *
	 * @param permissionSetNames the bare API names of the packaged permission sets
	 * @return the test user, created on first use in this transaction
	 */
	@NamespaceAccessible
	public static User withPermissionSets(List<String> permissionSetNames) {
		List<String> names = new List<String>(new Set<String>(permissionSetNames));
		names.sort();
		String key = String.join(names, ',');
		User cached = usersByKey.get(key);
		if (cached != null) {
			return cached;
		}
		String usernameStart = PREFIX + keyHash(key) + '.';
		List<User> existing = [
			SELECT Id, Username, ProfileId
			FROM User
			WHERE Username LIKE :(usernameStart + '%') AND IsActive = TRUE
			WITH SYSTEM_MODE
			ORDER BY CreatedDate DESC
			LIMIT 1
		];
		User person = existing.isEmpty() ? create(usernameStart, names) : existing[0];
		usersByKey.put(key, person);
		return person;
	}

	private static User create(String usernameStart, List<String> names) {
		User person = newUser('Test User', testProfileId(), usernameStart);
		person.Alias = 'barntest';
		person.Email = 'barn-test' + DOMAIN;
		person.FirstName = 'BarnCRM';
		return insertWith(person, names, true);
	}

	/**
	 * A user on the least privileged standard profile holding no permission set, inserted:
	 * for a test that proves what a person without BarnCRM access gets.
	 *
	 * @param lastName the user's last name, also the start of the alias and username
	 * @return the inserted user
	 */
	@NamespaceAccessible
	public static User standardUser(String lastName) {
		return standardUserWith(lastName, new List<String>());
	}

	/**
	 * A user on the least privileged standard profile holding only the packaged permission
	 * sets named here, inserted, so a test proves what those sets grant rather than what an
	 * administrator's profile allows.
	 *
	 * @param lastName the user's last name, also the start of the alias and username
	 * @param permissionSetNames the bare API names of the packaged permission sets
	 * @return the inserted user
	 */
	@NamespaceAccessible
	public static User standardUserWith(String lastName, List<String> permissionSetNames) {
		return insertWith(newStandardUser(lastName), permissionSetNames, false);
	}

	/**
	 * A user on the running user's own profile holding the packaged permission sets named
	 * here, inserted: a person of their own, with the access the profile gives, for a test that
	 * needs the org's own standard access no BarnCRM set declares (opportunities and campaigns
	 * for the Salesforce records mirror). In a customer org that installed for admins only, that
	 * profile also holds every BarnCRM custom permission, so never use it for a test about a
	 * BarnCRM permission a person lacks.
	 *
	 * @param lastName the user's last name, also the start of the alias and username
	 * @param permissionSetNames the bare API names of the packaged permission sets
	 * @return the inserted user
	 */
	@NamespaceAccessible
	public static User onRunningProfileWith(String lastName, List<String> permissionSetNames) {
		return insertWith(
			newUser(lastName, UserInfo.getProfileId(), usernameStart(lastName)),
			permissionSetNames,
			true
		);
	}

	/**
	 * A user on the least privileged standard profile, not yet inserted, with a username no
	 * other call can produce: for a test that sets more fields before inserting it. Its email is
	 * the last name at barncrm.example.invalid.
	 *
	 * @param lastName the user's last name, also the start of the alias and username
	 * @return the unsaved user
	 */
	@NamespaceAccessible
	public static User newStandardUser(String lastName) {
		return newUser(lastName, standardProfileId(), usernameStart(lastName));
	}

	/**
	 * A user on the least privileged standard profile with this first and last name and no
	 * permission set, inserted by an administrator: for a test that finds or lists people by
	 * name. The email and username start with the first name.
	 *
	 * @param firstName the user's first name
	 * @param lastName the user's last name
	 * @return the inserted user
	 */
	public static User standardUser(String firstName, String lastName) {
		String suffix = String.valueOf(Math.abs(Crypto.getRandomLong()));
		User person = new User(
			FirstName = firstName,
			LastName = lastName,
			Alias = 'oi' + suffix.right(6),
			Email = firstName.toLowerCase() + '.' + suffix + '@example.invalid',
			Username = firstName.toLowerCase() + '.' + suffix + '@barncrm.test.invalid',
			ProfileId = standardProfileId(),
			TimeZoneSidKey = 'America/Los_Angeles',
			LocaleSidKey = 'en_US',
			EmailEncodingKey = 'UTF-8',
			LanguageLocaleKey = 'en_US',
			IsActive = true
		);
		// Users are made as an administrator: the test user cannot.
		System.runAs(setupRunner()) {
			insert as system person;
		}
		return person;
	}

	/**
	 * The user a class's `@TestSetup` built under this last name with one of the builders here
	 * (or `TestDataFactory.createUser`), found again: for a class whose tests would otherwise
	 * build the same person, permission sets and field access in every method. The earliest
	 * such user is returned, so a test that builds another person of the same name still gets
	 * the one from setup.
	 *
	 * @param lastName the last name the setup gave the user
	 * @return the user, with the fields the builders set
	 */
	@NamespaceAccessible
	public static User fromSetup(String lastName) {
		List<User> found = [
			SELECT Id, Alias, Email, FirstName, LastName, ProfileId, Username
			FROM User
			WHERE Username LIKE :(usernameStart(lastName) + '%') AND IsActive = TRUE
			WITH SYSTEM_MODE
			ORDER BY CreatedDate ASC, Id ASC
			LIMIT 1
		];
		Assert.isFalse(found.isEmpty(), 'No user named ' + lastName + ' was built in this class\'s @TestSetup.');
		return found[0];
	}

	/**
	 * A user who may read every account and contact but edit none of them, whatever the org's
	 * sharing model, holding the packaged permission sets named here: for a test about a person
	 * who can see someone and may not change them.
	 *
	 * The profile edits nothing (Read Only, or Minimum Access - Salesforce where the org has
	 * no Read Only), and a permission set built here adds Read and View All on accounts and
	 * contacts. Under private sharing the people a test creates as another user are otherwise
	 * invisible, and a record the user cannot see cannot even be named in a lookup.
	 *
	 * @param lastName the user's last name, also the start of the alias and username
	 * @param permissionSetNames the bare API names of the packaged permission sets
	 * @return the inserted user
	 */
	@NamespaceAccessible
	public static User peopleReaderWith(String lastName, List<String> permissionSetNames) {
		User person = insertWith(
			newUser(lastName, readOnlyProfileId(), usernameStart(lastName)),
			permissionSetNames,
			false
		);
		System.runAs(setupRunner()) {
			String name = 'Barn_Read_All_People_' + Math.abs(Crypto.getRandomInteger());
			PermissionSet readAll = new PermissionSet(Name = name, Label = name);
			insert as system readAll;
			List<ObjectPermissions> grants = new List<ObjectPermissions>();
			for (String objectName : new List<String>{ 'Account', 'Contact' }) {
				grants.add(
					new ObjectPermissions(
						ParentId = readAll.Id,
						SobjectType = objectName,
						PermissionsRead = true,
						PermissionsViewAllRecords = true
					)
				);
			}
			insert as system grants;
			insert as system new PermissionSetAssignment(AssigneeId = person.Id, PermissionSetId = readAll.Id);
		}
		return person;
	}

	/**
	 * A user on Minimum Access - Salesforce holding only the packaged permission sets named
	 * here, inserted: for a test that proves what those sets grant on their own. The Standard
	 * User profile already gives create, edit and delete on accounts and contacts, so a test
	 * about a permission the packaged sets deliberately leave out needs this profile instead.
	 *
	 * @param lastName the user's last name, also the start of the alias and username
	 * @param permissionSetNames the bare API names of the packaged permission sets
	 * @return the inserted user
	 */
	@NamespaceAccessible
	public static User minimumAccessUserWith(String lastName, List<String> permissionSetNames) {
		return insertWith(
			newUser(lastName, minimumAccessProfileId(), usernameStart(lastName)),
			permissionSetNames,
			false
		);
	}

	private static final String MINIMUM_ACCESS = 'Minimum Access - Salesforce';
	private static final String READ_ONLY = 'Read Only';

	/**
	 * The profile `admin()`, `adminWith`, `adminWithInstalledModules` and `withPermissionSets`
	 * users are on: one that holds no BarnCRM custom permission and gives no standard access of
	 * its own (`minimumAccessProfileId`), so a test user's access is exactly what its permission
	 * sets and the standard access they declare give.
	 *
	 * @return the profile Id
	 */
	@NamespaceAccessible
	public static Id testProfileId() {
		return minimumAccessProfileId();
	}

	/**
	 * The user that test users, the permission sets built here and their assignments are made
	 * as: the user running the test when its profile has Modify All Data, otherwise the org's
	 * first active administrator. A test usually builds people inside
	 * `System.runAs(TestUsers.admin())`, and that admin is on Minimum Access, which cannot see
	 * profiles or create users and permission sets ("Required fields are missing: [ProfileId]",
	 * "DML operation INSERT not allowed on PermissionSet"). Running the setup DML in its own
	 * `System.runAs` also keeps it apart from the test's record DML (mixed DML).
	 *
	 * @return the user to pass to `System.runAs`
	 */
	@NamespaceAccessible
	public static User setupRunner() {
		if (cachedSetupRunnerId == null) {
			cachedSetupRunnerId = findSetupRunnerId();
		}
		return new User(Id = cachedSetupRunnerId);
	}

	private static Id cachedSetupRunnerId;

	/**
	 * Aborts a job as `setupRunner`: Salesforce lets only a user with Modify All Data abort one,
	 * which no test user holds, and a test aborts a job it started to run the job's work itself
	 * or one the org already had scheduled.
	 *
	 * @param jobId the AsyncApexJob or CronTrigger Id
	 */
	@NamespaceAccessible
	public static void abortJob(Id jobId) {
		System.runAs(setupRunner()) {
			System.abortJob(jobId);
		}
	}

	private static Id findSetupRunnerId() {
		Id runningId = UserInfo.getUserId();
		List<User> running = [
			SELECT Id
			FROM User
			WHERE Id = :runningId AND Profile.PermissionsModifyAllData = TRUE
			WITH SYSTEM_MODE
		];
		if (!running.isEmpty()) {
			return runningId;
		}
		List<User> admins = [
			SELECT Id
			FROM User
			WHERE
				IsActive = TRUE
				AND UserType = 'Standard'
				AND Profile.PermissionsModifyAllData = TRUE
				AND Profile.PermissionsManageUsers = TRUE
			WITH SYSTEM_MODE
			ORDER BY CreatedDate
			LIMIT 1
		];
		Assert.isFalse(
			admins.isEmpty(),
			'This org has no active administrator, so test users and permission sets cannot be made.'
		);
		return admins[0].Id;
	}

	/**
	 * The profile that gives no access of its own: Minimum Access - Salesforce, or, where the
	 * org's profile names are translated or renamed, the first Salesforce licence profile that
	 * reads no account or contact and cannot see Setup. Profile names are labels, so a name
	 * alone is never relied on.
	 *
	 * @return the profile Id
	 */
	@NamespaceAccessible
	public static Id minimumAccessProfileId() {
		if (cachedMinimumAccessProfileId != null) {
			return cachedMinimumAccessProfileId;
		}
		Id found = profileNamed(MINIMUM_ACCESS);
		if (found == null) {
			found = firstProfileWithout(true);
		}
		Assert.isNotNull(
			found,
			'This org has no profile without access to accounts and contacts, so a user whose ' +
			'access comes only from permission sets cannot be built.'
		);
		cachedMinimumAccessProfileId = found;
		return withoutInstallGrants(found);
	}

	private static Id cachedMinimumAccessProfileId;

	/**
	 * A profile that edits no account or contact: Read Only, then Minimum Access - Salesforce,
	 * then, where the names are translated or renamed, the first Salesforce licence profile
	 * that edits neither.
	 *
	 * @return the profile Id
	 */
	@NamespaceAccessible
	public static Id readOnlyProfileId() {
		Id named = profileNamed(READ_ONLY);
		if (named == null) {
			named = profileNamed(MINIMUM_ACCESS);
		}
		if (named == null) {
			named = firstProfileWithout(false);
		}
		Assert.isNotNull(
			named,
			'This org has no profile without edit access to accounts and contacts, so a user ' +
			'who may read people but not edit them cannot be built.'
		);
		return withoutInstallGrants(named);
	}

	private static Id profileNamed(String name) {
		List<Profile> named = [SELECT Id FROM Profile WHERE Name = :name WITH SYSTEM_MODE LIMIT 1];
		return named.isEmpty() ? null : named[0].Id;
	}

	/**
	 * The first Salesforce licence profile, without Modify All Data or View Setup, whose own
	 * permissions give no edit (or, with `noReadEither`, no read) on accounts and contacts.
	 */
	@TestVisible
	private static Id firstProfileWithout(Boolean noReadEither) {
		List<ObjectPermissions> grants = noReadEither
			? [
					SELECT Parent.ProfileId
					FROM ObjectPermissions
					WHERE
						Parent.IsOwnedByProfile = TRUE
						AND SobjectType IN ('Account', 'Contact')
						AND PermissionsRead = TRUE
					WITH SYSTEM_MODE
			  ]
			: [
					SELECT Parent.ProfileId
					FROM ObjectPermissions
					WHERE
						Parent.IsOwnedByProfile = TRUE
						AND SobjectType IN ('Account', 'Contact')
						AND PermissionsEdit = TRUE
					WITH SYSTEM_MODE
			  ];
		Set<Id> granting = new Set<Id>();
		for (ObjectPermissions grant : grants) {
			granting.add(grant.Parent.ProfileId);
		}
		// A Salesforce licence profile first (SFDC sorts after AUL), then, in an org with only
		// Salesforce Platform licences, a Platform one.
		List<Profile> candidates = [
			SELECT Id
			FROM Profile
			WHERE
				UserLicense.LicenseDefinitionKey IN ('SFDC', 'AUL')
				AND PermissionsModifyAllData = FALSE
				AND PermissionsViewSetup = FALSE
				AND Id NOT IN :granting
			WITH SYSTEM_MODE
			ORDER BY UserLicense.LicenseDefinitionKey DESC, Name
			LIMIT 1
		];
		return candidates.isEmpty() ? null : candidates[0].Id;
	}

	/**
	 * The least privileged standard profile: Standard User, or when the org does not call it
	 * that (Profile.Name is the translated label), the first standard profile that is not System
	 * Administrator. Never "any standard profile", which also matches System Administrator and
	 * would silently disarm a test about a denied user.
	 *
	 * @return the profile Id
	 */
	@NamespaceAccessible
	public static Id standardProfileId() {
		if (cachedStandardProfileId == null) {
			List<Profile> named = [
				SELECT Id
				FROM Profile
				WHERE Name = 'Standard User'
				WITH SYSTEM_MODE
				LIMIT 1
			];
			if (named.isEmpty()) {
				named = [
					SELECT Id
					FROM Profile
					WHERE UserType = 'Standard' AND PermissionsModifyAllData = FALSE
					WITH SYSTEM_MODE
					ORDER BY Name
					LIMIT 1
				];
			}
			Assert.isFalse(
				named.isEmpty(),
				'This org has no standard profile other than System Administrator, so the ' +
				'tests cannot build a user who lacks administrator access.'
			);
			cachedStandardProfileId = named[0].Id;
		}
		return withoutInstallGrants(cachedStandardProfileId);
	}

	private static String usernameStart(String lastName) {
		return PREFIX + lastName.replaceAll('[^A-Za-z0-9]', '').toLowerCase() + '.';
	}

	private static User newUser(String lastName, Id profileId, String usernameStart) {
		return new User(
			Alias = lastName.deleteWhitespace().left(8),
			// The last name at the test domain, so a test can name the person by address
			// (the error digest recipients are listed by email).
			Email = lastName.replaceAll('[^A-Za-z0-9]', '') + DOMAIN,
			EmailEncodingKey = 'UTF-8',
			LastName = lastName,
			LanguageLocaleKey = 'en_US',
			LocaleSidKey = 'en_US',
			ProfileId = profileId,
			TimeZoneSidKey = 'GMT',
			Username = usernameStart + System.now().getTime() + Crypto.getRandomInteger() + DOMAIN
		);
	}

	/**
	 * The objects whose standard fields the suite's test data reads and writes freely. Every
	 * permissionable standard field of each (an address as a whole) is given Read and
	 * Edit by a permission set built here: Minimum Access - Salesforce grants no standard field,
	 * and an org's own System Administrator profile may hide some (a real org can grant only the
	 * fields it uses), and a test that inserts or queries one then fails with "fields being
	 * inaccessible" or "No such column". The standard fields BarnCRM's features need are the ones
	 * its permission sets declare (`StandardAccessNeeds`); this is the test data's own access.
	 */
	private static final List<String> STANDARD_FIELD_OBJECTS = new List<String>{ 'Contact', 'Account' };

	private static Id cachedFieldAccessSetId;

	/**
	 * Gives a user Read and Edit on every standard field of accounts and contacts
	 * (`STANDARD_FIELD_OBJECTS`), from a permission set built in the test, so the test no
	 * longer depends on which of them the org's profiles grant. For a user built outside
	 * `TestUsers`, for example by `TestDataFactory.createUser`. Never given to the `standardUser*`
	 * users, whose tests prove what least privilege denies.
	 *
	 * @param person the inserted user
	 * @return the same user
	 */
	@NamespaceAccessible
	public static User grantStandardFieldAccess(User person) {
		System.runAs(setupRunner()) {
			assignFieldAccess(person);
		}
		return person;
	}

	/** Must run in a system context (a runAs of the running user): it writes setup objects. */
	private static void assignFieldAccess(User person) {
		if (cachedFieldAccessSetId == null) {
			String name = 'Barn_Test_Field_Access_' + Math.abs(Crypto.getRandomInteger());
			PermissionSet fieldAccess = new PermissionSet(Name = name, Label = name);
			insert as system fieldAccess;
			// Read on Account depends on Read on Contact, so Contact is written first.
			insert as system new ObjectPermissions(
				ParentId = fieldAccess.Id,
				SobjectType = 'Contact',
				PermissionsRead = true
			);
			insert as system new ObjectPermissions(
				ParentId = fieldAccess.Id,
				SobjectType = 'Account',
				PermissionsRead = true
			);
			List<FieldPermissions> grants = new List<FieldPermissions>();
			Set<String> granted = new Set<String>();
			for (String objectName : STANDARD_FIELD_OBJECTS) {
				Map<String, Schema.SObjectField> fieldMap = Schema.getGlobalDescribe()
					.get(objectName)
					.getDescribe()
					.fields.getMap();
				for (Schema.DescribeFieldResult field : standardFieldsOf(objectName)) {
					// An address part's access is granted on its address (ShippingAddress): a grant
					// on the part itself is refused.
					String compound = field.getCompoundFieldName();
					Boolean addressPart =
						compound != null &&
						fieldMap.containsKey(compound) &&
						fieldMap.get(compound).getDescribe().getType() == Schema.DisplayType.ADDRESS;
					String fieldName = objectName + '.' + (addressPart ? compound : field.getName());
					if (!granted.add(fieldName)) {
						continue;
					}
					grants.add(
						new FieldPermissions(
							ParentId = fieldAccess.Id,
							SobjectType = objectName,
							Field = fieldName,
							PermissionsRead = true,
							PermissionsEdit = !field.isCalculated() && !field.isAutoNumber()
						)
					);
				}
			}
			insertGrantsLeniently(grants);
			cachedFieldAccessSetId = fieldAccess.Id;
		}
		// The suite's own users already hold it; a second assignment is refused as a duplicate.
		Integer held = [
			SELECT COUNT()
			FROM PermissionSetAssignment
			WHERE AssigneeId = :person.Id AND PermissionSetId = :cachedFieldAccessSetId
			WITH SYSTEM_MODE
		];
		if (held == 0) {
			insert as system new PermissionSetAssignment(
				AssigneeId = person.Id,
				PermissionSetId = cachedFieldAccessSetId
			);
		}
	}

	/** Every permissionable standard field of the object, an address through its parts. */
	private static List<Schema.DescribeFieldResult> standardFieldsOf(String objectName) {
		List<Schema.DescribeFieldResult> fields = new List<Schema.DescribeFieldResult>();
		Set<String> seen = new Set<String>();
		for (List<Schema.DescribeFieldResult> parts : partsOf(objectName).values()) {
			for (Schema.DescribeFieldResult field : parts) {
				if (!field.isCustom() && seen.add(field.getName())) {
					fields.add(field);
				}
			}
		}
		return fields;
	}

	/**
	 * Inserts field permissions, leaving out a row the org refuses (a field this edition makes
	 * read only), first by giving it Read alone, then by dropping it, so one field the org treats
	 * differently never fails every test. Must run in a system context.
	 */
	private static void insertGrantsLeniently(List<FieldPermissions> grants) {
		List<FieldPermissions> readOnly = new List<FieldPermissions>();
		List<Database.SaveResult> results = Database.insert(grants, false, AccessLevel.SYSTEM_MODE);
		for (Integer index = 0; index < results.size(); index++) {
			if (!results[index].isSuccess() && grants[index].PermissionsEdit) {
				FieldPermissions retry = grants[index].clone(false, true);
				retry.PermissionsEdit = false;
				readOnly.add(retry);
			}
		}
		if (!readOnly.isEmpty()) {
			Database.insert(readOnly, false, AccessLevel.SYSTEM_MODE);
		}
	}

	private static User insertWith(User person, List<String> names, Boolean withFieldAccess) {
		List<PermissionSet> packaged = packagedPermissionSets(names);
		// A user and its assignments are setup objects: written in their own context, so the
		// data the test writes next does not break the mixed DML rule.
		System.runAs(setupRunner()) {
			clearProfileGrants(person.ProfileId);
			insert as system person;
			List<PermissionSetAssignment> assignments = new List<PermissionSetAssignment>();
			for (PermissionSet permissionSet : packaged) {
				assignments.add(
					new PermissionSetAssignment(AssigneeId = person.Id, PermissionSetId = permissionSet.Id)
				);
			}
			insert as system assignments;
			assignEntries(person, declaredEntries(names));
			if (withFieldAccess) {
				assignFieldAccess(person);
			}
		}
		return person;
	}

	/** The profiles already cleared in this transaction. */
	private static Set<Id> clearedProfileIds = new Set<Id>();

	/**
	 * Takes BarnCRM's custom permissions off a test user's profile for the rest of the test (the
	 * removal is rolled back with it). An "Install for All Users" gives every profile all of them,
	 * and that is how Salesforce installs Core in the build org of a package that
	 * depends on it, so there a staff user on Minimum Access held Manage BarnCRM Settings whatever
	 * sets it held, and every "staff are refused" test failed. A profile with Modify All Data is
	 * left alone. Only under a namespace: in a source org no profile holds them. Must run in a
	 * system context (a runAs of the running user): it writes setup objects.
	 */
	private static void clearProfileGrants(Id profileId) {
		String namespace = NamespaceUtil.namespacePrefix();
		if (namespace == null || profileId == null || !clearedProfileIds.add(profileId)) {
			return;
		}
		List<Profile> profile = [
			SELECT Id
			FROM Profile
			WHERE Id = :profileId AND PermissionsModifyAllData = FALSE
			WITH SYSTEM_MODE
			LIMIT 1
		];
		if (profile.isEmpty()) {
			return;
		}
		Set<Id> permissionIds = new Map<Id, CustomPermission>(
				[SELECT Id FROM CustomPermission WHERE NamespacePrefix = :namespace WITH SYSTEM_MODE]
			)
			.keySet();
		List<SetupEntityAccess> grants = [
			SELECT Id
			FROM SetupEntityAccess
			WHERE Parent.ProfileId = :profileId AND Parent.IsOwnedByProfile = TRUE AND SetupEntityId IN :permissionIds
			WITH SYSTEM_MODE
		];
		if (!grants.isEmpty()) {
			Database.delete(grants, false, AccessLevel.SYSTEM_MODE);
		}
		// The same install gives every profile the package's object access, so a staff user on
		// Standard User could create a record only an admin set allows. ObjectPermissions cannot be
		// filtered on the namespace in SOQL, so it is matched here. Its field grants (about 440 on
		// Minimum Access) stay: deleting them took about 70 seconds per profile, in nearly every
		// test class's setup, which ran a Nonprofit package build past Salesforce's package creation
		// time limit, and no module test needs them gone (every module's tests pass with them, in
		// an org where Core is installed for all users).
		String prefix = namespace + '__';
		List<SObject> access = new List<SObject>();
		for (ObjectPermissions grant : [
			SELECT Id, SobjectType
			FROM ObjectPermissions
			WHERE Parent.ProfileId = :profileId AND Parent.IsOwnedByProfile = TRUE
			WITH SYSTEM_MODE
		]) {
			if (grant.SobjectType.startsWith(prefix)) {
				access.add(grant);
			}
		}
		if (!access.isEmpty()) {
			Database.delete(access, false, AccessLevel.SYSTEM_MODE);
		}
	}

	/**
	 * Clears a profile's install grants (`clearProfileGrants`) before a test uses it, so a user a
	 * test inserts on it directly, not through `insertWith`, starts as an Admins Only install
	 * would leave it. Runs as the setup runner, so the test's own data DML stays legal.
	 */
	private static Id withoutInstallGrants(Id profileId) {
		if (NamespaceUtil.namespacePrefix() != null && profileId != null && !clearedProfileIds.contains(profileId)) {
			System.runAs(setupRunner()) {
				clearProfileGrants(profileId);
			}
		}
		return profileId;
	}

	/**
	 * Gives a user, from a permission set built in the test, the standard access the source
	 * permission sets named here declare (`StandardAccessNeeds`): for a user built outside
	 * `TestUsers` and given those sets or a role that holds them, since a packaged set carries no
	 * standard access. The builders here already do this for the sets they assign.
	 *
	 * @param person the inserted user
	 * @param permissionSetNames the bare API names of the BarnCRM permission sets the user holds
	 * @return the same user
	 */
	@NamespaceAccessible
	public static User grantStandardAccess(User person, List<String> permissionSetNames) {
		System.runAs(setupRunner()) {
			assignEntries(person, declaredEntries(permissionSetNames));
		}
		return person;
	}

	/**
	 * Gives a user the standard access the permission sets in a BarnCRM role (a permission set
	 * group) declare, as `grantStandardAccess` does for sets: for a test that assigns the role.
	 *
	 * @param person the inserted user
	 * @param roleDeveloperName the DeveloperName of the packaged permission set group
	 * @return the same user
	 */
	@NamespaceAccessible
	public static User grantRoleStandardAccess(User person, String roleDeveloperName) {
		List<String> names = new List<String>();
		for (PermissionSetGroupComponent component : [
			SELECT PermissionSet.Name
			FROM PermissionSetGroupComponent
			WHERE PermissionSetGroup.DeveloperName = :roleDeveloperName
			WITH SYSTEM_MODE
		]) {
			names.add(component.PermissionSet.Name);
		}
		return grantStandardAccess(person, names);
	}

	/**
	 * Gives a user standard access no BarnCRM permission set declares, from a permission set
	 * built in the test, for a test whose subject needs it (Edit Tasks for a feature that logs a
	 * task, Customize Application for setup). Entries as in `StandardAccessNeeds`:
	 * `object:Task:R`, `object:Contact:RCED`, `field:Contact.Department:RE`,
	 * `user:EditTask`, and `field:Individual.*:RE` for every permissionable field of an object.
	 * A user permission's dependencies are added as Salesforce names them.
	 *
	 * @param person the inserted user
	 * @param entries the access to give
	 * @return the same user
	 */
	@NamespaceAccessible
	public static User grantAccess(User person, List<String> entries) {
		System.runAs(setupRunner()) {
			assignEntries(person, entries);
		}
		return person;
	}

	/**
	 * A Standard User holding a copy, made in the test, of one BarnCRM permission set without the
	 * fields named, plus the standard access that set declares and `grantStandardFieldAccess`:
	 * for a test about someone without access to a field. A packaged set cannot be changed in an
	 * org that installed it, so the test copies it rather than taking the field out.
	 * The copy carries the set's object, field, custom permission and Apex class access.
	 *
	 * @param lastName the user's last name, also the start of the alias and username
	 * @param permissionSetName the bare API name of the BarnCRM permission set to copy
	 * @param withoutFields the fields the copy leaves out, each as `Object.Field` from a describe
	 * @return the inserted user
	 */
	@NamespaceAccessible
	public static User withCopyWithoutFields(String lastName, String permissionSetName, List<String> withoutFields) {
		User person = newUser(lastName, standardProfileId(), usernameStart(lastName));
		Id sourceId = packagedPermissionSets(new List<String>{ permissionSetName })[0].Id;
		System.runAs(setupRunner()) {
			insert as system person;
			PermissionSet copy = new PermissionSet(
				Name = 'Barn_Test_Copy_' + Math.abs(Crypto.getRandomInteger()),
				Label = 'Barn Test Copy ' + permissionSetName
			);
			insert as system copy;
			copyObjectAccess(sourceId, copy.Id);
			Set<String> leftOut = new Set<String>(withoutFields);
			List<FieldPermissions> fields = new List<FieldPermissions>();
			for (FieldPermissions grant : [
				SELECT SobjectType, Field, PermissionsRead, PermissionsEdit
				FROM FieldPermissions
				WHERE ParentId = :sourceId
				WITH SYSTEM_MODE
			]) {
				if (!leftOut.contains(grant.Field)) {
					FieldPermissions copied = grant.clone(false, true);
					copied.ParentId = copy.Id;
					fields.add(copied);
				}
			}
			insertGrantsLeniently(fields);
			List<SetupEntityAccess> entities = new List<SetupEntityAccess>();
			for (SetupEntityAccess access : [
				SELECT SetupEntityId
				FROM SetupEntityAccess
				WHERE ParentId = :sourceId AND SetupEntityType IN ('CustomPermission', 'ApexClass')
				WITH SYSTEM_MODE
			]) {
				entities.add(new SetupEntityAccess(ParentId = copy.Id, SetupEntityId = access.SetupEntityId));
			}
			Database.insert(entities, false, AccessLevel.SYSTEM_MODE);
			insert as system new PermissionSetAssignment(AssigneeId = person.Id, PermissionSetId = copy.Id);
			assignEntries(person, declaredEntries(new List<String>{ permissionSetName }));
			assignFieldAccess(person);
		}
		return person;
	}

	/**
	 * Copies a set's object permissions, retrying once the rows the org refused, since a detail
	 * object's access needs its master's first. Must run in a system context.
	 */
	private static void copyObjectAccess(Id sourceId, Id copyId) {
		List<ObjectPermissions> pending = new List<ObjectPermissions>();
		for (ObjectPermissions grant : [
			SELECT
				SobjectType,
				PermissionsRead,
				PermissionsCreate,
				PermissionsEdit,
				PermissionsDelete,
				PermissionsViewAllRecords,
				PermissionsModifyAllRecords
			FROM ObjectPermissions
			WHERE ParentId = :sourceId
			WITH SYSTEM_MODE
		]) {
			ObjectPermissions copied = grant.clone(false, true);
			copied.ParentId = copyId;
			pending.add(copied);
		}
		for (Integer pass = 0; pass < 2 && !pending.isEmpty(); pass++) {
			List<ObjectPermissions> refused = new List<ObjectPermissions>();
			List<Database.SaveResult> results = Database.insert(pending, false, AccessLevel.SYSTEM_MODE);
			for (Integer index = 0; index < results.size(); index++) {
				if (!results[index].isSuccess()) {
					refused.add(pending[index].clone(false, true));
				}
			}
			pending = refused;
		}
	}

	/** The `StandardAccessNeeds` entries of the sets named, in order, without repeats. */
	private static List<String> declaredEntries(List<String> permissionSetNames) {
		List<String> entries = new List<String>();
		for (String name : permissionSetNames) {
			List<String> declared = StandardAccessNeeds.GRANTS.get(name);
			if (declared != null) {
				entries.addAll(declared);
			}
		}
		return entries;
	}

	/** The standard access permission set built for each set of entries in this transaction. */
	private static Map<String, Id> standardAccessSetIds = new Map<String, Id>();

	/**
	 * Assigns the user a permission set holding these entries, built once per distinct set of
	 * entries per transaction. Must run in a system context (a runAs of the running user).
	 */
	private static void assignEntries(User person, List<String> entries) {
		List<String> unique = new List<String>(new Set<String>(entries));
		if (unique.isEmpty()) {
			return;
		}
		unique.sort();
		String key = String.join(unique, ',');
		Id setId = standardAccessSetIds.get(key);
		if (setId == null) {
			setId = buildStandardAccessSet(unique);
			standardAccessSetIds.put(key, setId);
		}
		insert as system new PermissionSetAssignment(AssigneeId = person.Id, PermissionSetId = setId);
	}

	/** Object permission letters, in the order `StandardAccessNeeds` writes them. */
	private static final Map<String, String> OBJECT_FLAG_FIELDS = new Map<String, String>{
		'R' => 'PermissionsRead',
		'C' => 'PermissionsCreate',
		'E' => 'PermissionsEdit',
		'D' => 'PermissionsDelete',
		'V' => 'PermissionsViewAllRecords',
		'M' => 'PermissionsModifyAllRecords'
	};

	/**
	 * Builds the permission set: user permissions on the set itself, then object permissions
	 * one object per statement (Contact before Account, as the platform checks one against the
	 * other), then field permissions. A compound field (an address) is granted through its
	 * parts. A field or user permission this org does not have is left out.
	 */
	private static Id buildStandardAccessSet(List<String> entries) {
		Map<String, Set<String>> objectFlags = new Map<String, Set<String>>();
		Map<String, Set<String>> fieldFlags = new Map<String, Set<String>>();
		PermissionSet standardAccess = new PermissionSet();
		Map<String, Schema.SObjectField> permissionFields = Schema.SObjectType.PermissionSet.fields.getMap();
		for (String entry : entries) {
			List<String> parts = entry.split(':');
			if (parts[0] == 'user') {
				if (permissionFields.containsKey('permissions' + parts[1].toLowerCase())) {
					standardAccess.put('Permissions' + parts[1], true);
				}
			} else if (parts[0] == 'object') {
				flagsOf(objectFlags, parts[1]).addAll(parts[2].split(''));
			} else if (parts[0] == 'field') {
				flagsOf(fieldFlags, parts[1]).addAll(parts[2].split(''));
			}
		}
		// A field permission needs read on its object, and read on a contact needs read on accounts.
		for (String field : fieldFlags.keySet()) {
			flagsOf(objectFlags, field.substringBefore('.')).add('R');
		}
		if (objectFlags.containsKey('Contact')) {
			flagsOf(objectFlags, 'Account').add('R');
		}
		String name = 'Barn_Test_Standard_Access_' + Math.abs(Crypto.getRandomInteger());
		standardAccess.Name = name;
		standardAccess.Label = name;
		insertWithDependencies(standardAccess, permissionFields);
		List<String> objectNames = new List<String>(objectFlags.keySet());
		objectNames.sort();
		if (objectFlags.containsKey('Contact')) {
			objectNames.remove(objectNames.indexOf('Contact'));
			objectNames.add(0, 'Contact');
		}
		List<ObjectPermissions> refused = new List<ObjectPermissions>();
		for (String objectName : objectNames) {
			ObjectPermissions grant = new ObjectPermissions(ParentId = standardAccess.Id, SobjectType = objectName);
			for (String flag : objectFlags.get(objectName)) {
				if (OBJECT_FLAG_FIELDS.containsKey(flag)) {
					grant.put(OBJECT_FLAG_FIELDS.get(flag), true);
				}
			}
			// An object this org's edition lacks is left out rather than failing every test.
			if (!Database.insert(grant, false, AccessLevel.SYSTEM_MODE).isSuccess()) {
				refused.add(grant.clone(false, true));
			}
		}
		// A detail object's access needs its master's, which may sort after it (Form_Version__c).
		for (ObjectPermissions grant : refused) {
			Database.insert(grant, false, AccessLevel.SYSTEM_MODE);
		}
		List<FieldPermissions> fieldGrants = new List<FieldPermissions>();
		for (String field : fieldFlags.keySet()) {
			Boolean editable = fieldFlags.get(field).contains('E');
			for (Schema.DescribeFieldResult part : permissionableParts(field)) {
				fieldGrants.add(
					new FieldPermissions(
						ParentId = standardAccess.Id,
						SobjectType = field.substringBefore('.'),
						Field = field.substringBefore('.') + '.' + part.getName(),
						PermissionsRead = true,
						PermissionsEdit = editable && !part.isCalculated() && !part.isAutoNumber()
					)
				);
			}
		}
		insertGrantsLeniently(fieldGrants);
		return standardAccess.Id;
	}

	private static final String DEPENDS_ON = 'depends on permission(s): ';

	/**
	 * Inserts the permission set, adding the user permissions Salesforce says an entry depends
	 * on ("Permission ViewSetup depends on permission(s): ViewRoles"), as an admin granting the
	 * entry in Setup must too. A metadata deploy adds them by itself; DML refuses instead. Must
	 * run in a system context.
	 */
	private static void insertWithDependencies(PermissionSet standardAccess, Map<String, Schema.SObjectField> fields) {
		for (Integer attempt = 0; attempt < 5; attempt++) {
			Database.SaveResult result = Database.insert(standardAccess, false, AccessLevel.SYSTEM_MODE);
			if (result.isSuccess()) {
				return;
			}
			Boolean added = false;
			for (Database.Error error : result.getErrors()) {
				String message = error.getMessage();
				if (!message.contains(DEPENDS_ON)) {
					continue;
				}
				for (String needed : message.substringAfter(DEPENDS_ON).split(',')) {
					String permission = needed.trim().removeEnd('.');
					String field = 'Permissions' + permission;
					if (
						String.isNotBlank(permission) &&
						fields.containsKey(field.toLowerCase()) &&
						standardAccess.get(field) != true
					) {
						standardAccess.put(field, true);
						added = true;
					}
				}
			}
			Assert.isTrue(added, 'The test permission set was refused: ' + result.getErrors());
		}
		Assert.fail('The test permission set was still refused after adding what it depends on.');
	}

	private static Set<String> flagsOf(Map<String, Set<String>> flags, String key) {
		if (!flags.containsKey(key)) {
			flags.put(key, new Set<String>());
		}
		return flags.get(key);
	}

	/**
	 * The field, or for a compound field such as Contact.MailingAddress its parts, that field
	 * permissions can be given on in this org. Empty for an object or field it does not have.
	 */
	private static List<Schema.DescribeFieldResult> permissionableParts(String qualifiedField) {
		Map<String, List<Schema.DescribeFieldResult>> byName = partsOf(qualifiedField.substringBefore('.'));
		String fieldName = qualifiedField.substringAfter('.');
		if (fieldName == EVERY_FIELD) {
			List<Schema.DescribeFieldResult> every = new List<Schema.DescribeFieldResult>();
			Set<String> seen = new Set<String>();
			for (List<Schema.DescribeFieldResult> parts : byName.values()) {
				for (Schema.DescribeFieldResult part : parts) {
					if (seen.add(part.getName())) {
						every.add(part);
					}
				}
			}
			return every;
		}
		List<Schema.DescribeFieldResult> parts = byName.get(fieldName.toLowerCase());
		return parts == null ? new List<Schema.DescribeFieldResult>() : parts;
	}

	/** A field entry's name for every permissionable field of its object: `field:Individual.*:RE`. */
	private static final String EVERY_FIELD = '*';

	/**
	 * Read and Edit on the Individual object and every field of it, as `grantAccess` entries: the
	 * record access a person erasure needs where the org links people to Individuals. BarnCRM Erase People carries no record access: the erasure runs with the
	 * eraser's own, which an administrator's profile gives in a customer org.
	 */
	@NamespaceAccessible
	public static final List<String> INDIVIDUAL_ACCESS = new List<String>{
		'object:Individual:RE',
		'field:Individual.*:RE'
	};

	private static Map<String, List<Schema.DescribeFieldResult>> partsOf(String objectName) {
		String key = objectName.toLowerCase();
		if (!partsByObject.containsKey(key)) {
			partsByObject.put(key, permissionableFieldsOf(key));
		}
		return partsByObject.get(key);
	}

	/** Per object, lower-case field name to the permissionable fields it grants. */
	private static Map<String, Map<String, List<Schema.DescribeFieldResult>>> partsByObject = new Map<String, Map<String, List<Schema.DescribeFieldResult>>>();

	/**
	 * Each permissionable field of the object under its own name and, for a part of a compound
	 * field, under the compound field's name too. Salesforce grants a standard address as a whole
	 * and refuses a grant on its parts, which the lenient insert passes over.
	 */
	private static Map<String, List<Schema.DescribeFieldResult>> permissionableFieldsOf(String objectName) {
		Map<String, List<Schema.DescribeFieldResult>> byName = new Map<String, List<Schema.DescribeFieldResult>>();
		Schema.SObjectType objectType = Schema.getGlobalDescribe().get(objectName);
		if (objectType == null) {
			return byName;
		}
		for (Schema.SObjectField candidate : objectType.getDescribe().fields.getMap().values()) {
			Schema.DescribeFieldResult described = candidate.getDescribe();
			if (!described.isPermissionable()) {
				continue;
			}
			List<String> names = new List<String>{ described.getName().toLowerCase() };
			if (described.getCompoundFieldName() != null) {
				names.add(described.getCompoundFieldName().toLowerCase());
			}
			for (String name : names) {
				if (!byName.containsKey(name)) {
					byName.put(name, new List<Schema.DescribeFieldResult>());
				}
				byName.get(name).add(described);
			}
		}
		return byName;
	}

	/**
	 * One permission set per name, preferring the one in this package's namespace when a
	 * subscriber org also has its own set of the same name.
	 *
	 * @param names the bare API names asked for
	 * @return the permission sets to assign
	 */
	private static List<PermissionSet> packagedPermissionSets(List<String> names) {
		Map<String, PermissionSet> byName = permissionSetsByName(names);
		for (String name : names) {
			Assert.isTrue(
				byName.containsKey(name),
				'This org does not have the packaged permission set ' +
					name +
					', so the test user cannot be given it. Deploy the package metadata into ' +
					'the org before running the tests.'
			);
		}
		return byName.values();
	}

	/**
	 * The permission sets with these bare API names, one per name, preferring the one in this
	 * package's namespace (NamespaceUtil.prefix()) when a subscriber org also has its own set of
	 * the same name. A name the org does not have is simply absent from the map.
	 *
	 * @param names the bare API names asked for
	 * @return the chosen permission set per name
	 */
	@NamespaceAccessible
	public static Map<String, PermissionSet> permissionSetsByName(List<String> names) {
		String namespace = NamespaceUtil.prefix().removeEnd('__');
		Map<String, PermissionSet> byName = new Map<String, PermissionSet>();
		for (PermissionSet candidate : [
			SELECT Id, Name, NamespacePrefix
			FROM PermissionSet
			WHERE Name IN :names AND IsOwnedByProfile = FALSE
			WITH SYSTEM_MODE
		]) {
			Boolean ours = String.isBlank(namespace)
				? String.isBlank(candidate.NamespacePrefix)
				: candidate.NamespacePrefix == namespace;
			if (ours || !byName.containsKey(candidate.Name)) {
				byName.put(candidate.Name, candidate);
			}
		}
		return byName;
	}

	private static String keyHash(String key) {
		return EncodingUtil.convertToHex(Crypto.generateDigest('MD5', Blob.valueOf(key))).left(10);
	}

	/**
	 * Moves a test user to a time zone at least eleven hours from the org's (Pacific/Pago_Pago
	 * for an org at or east of GMT, Pacific/Kiritimati otherwise) and returns a moment two days
	 * ago, near midnight in one of the two zones, that falls on a different calendar date for
	 * that user than for the org. For tests that a date comes from `OrgDate`, not the running
	 * user's time zone.
	 *
	 * @param person a test user, updated here
	 * @return the moment, whose `OrgDate.dateOf` differs from its date in the user's zone
	 */
	@NamespaceAccessible
	public static Datetime inAnotherTimeZone(User person) {
		String orgZone = OrgDate.zone().getID();
		String userZone = OrgDate.zone().getOffset(Datetime.now()) >= 0 ? 'Pacific/Pago_Pago' : 'Pacific/Kiritimati';
		person.TimeZoneSidKey = userZone;
		System.runAs(setupRunner()) {
			update person;
		}
		Date day = Date.today().addDays(-2);
		for (Integer hour = 0; hour < 24; hour++) {
			Datetime moment = Datetime.newInstanceGmt(day, Time.newInstance(hour, 30, 0, 0));
			if (moment.format('yyyy-MM-dd', orgZone) != moment.format('yyyy-MM-dd', userZone)) {
				return moment;
			}
		}
		return null;
	}
}

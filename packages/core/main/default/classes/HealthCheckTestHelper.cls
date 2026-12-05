/**
 * Test users for the Health Check and coexistence tests.
 *
 * Two people appear in these tests: Maria, the operations manager, who holds the Manage
 * BarnCRM Settings permission, and Priya, the program coordinator, who does not and who is
 * the reason the access checks are gated at all.
 *
 * The permission comes from the packaged custom permission, not from a copy of it, and its
 * absence fails loudly. A test that quietly does nothing because a dependency has not merged
 * yet is the one failure mode a test exists to prevent.
 */
@IsTest
@NamespaceAccessible
public class HealthCheckTestHelper {
	/** The packaged role an administrator of BarnCRM is given (admin guide, Access). */
	private static final String ADMIN_PERMISSION_SET = HealthCheckService.PERMISSION_SET_ADMIN;

	/**
	 * Maria: a user holding the Manage BarnCRM Settings custom permission, and the packaged
	 * BarnCRM Admin permission set that carries it in a real org.
	 *
	 * Both, because the permission alone does not describe anybody. The custom permission is
	 * what the settings console and Health Check check, so a test that only granted that would
	 * still exercise the gate, but it would exercise it as a user who cannot exist: the admin
	 * guide tells Maria to ask for the BarnCRM Admin role, and that role is what gives her
	 * create access on Setting Change, which every audited settings save writes in user mode.
	 * Without it these tests failed
	 * on the audit row rather than on anything they were written to check.
	 */
	@NamespaceAccessible
	public static User mariaWithManageSettings() {
		List<CustomPermission> permissions = [
			SELECT Id
			FROM CustomPermission
			WHERE DeveloperName = :HealthCheckService.MANAGE_SETTINGS
			LIMIT 1
		];
		System.assert(
			!permissions.isEmpty(),
			'The Manage BarnCRM Settings custom permission is not in this org. It ships with ' +
			'the settings console, which has to merge before these tests mean anything.'
		);

		List<PermissionSet> packaged = [
			SELECT Id
			FROM PermissionSet
			WHERE Name = :ADMIN_PERMISSION_SET
			LIMIT 1
		];
		System.assert(
			!packaged.isEmpty(),
			'The BarnCRM Admin permission set is not in this org. It is the role the admin ' +
				'guide tells Maria to ask for, and it carries the object access an audited ' +
				'settings save needs, so these tests are about nobody without it.'
		);

		User maria = newUser('maria');
		String suffix = String.valueOf(System.now().getTime());
		PermissionSet grant = new PermissionSet(
			Name = 'Health_Check_Test_' + suffix,
			Label = 'Health Check test ' + suffix
		);

		System.runAs(currentUser()) {
			insert grant;
			insert new SetupEntityAccess(ParentId = grant.Id, SetupEntityId = permissions[0].Id);
			insert maria;
			insert new List<PermissionSetAssignment>{
				new PermissionSetAssignment(AssigneeId = maria.Id, PermissionSetId = grant.Id),
				new PermissionSetAssignment(AssigneeId = maria.Id, PermissionSetId = packaged[0].Id)
			};
		}
		// A packaged permission set loses its standard object and field access at install.
		return TestUsers.grantStandardAccess(maria, new List<String>{ ADMIN_PERMISSION_SET });
	}

	/**
	 * Priya: an ordinary user with no packaged permission at all.
	 *
	 * Every test that means "without the permission" has to run as her. Without a System.runAs
	 * it runs as whoever is running the tests, and in any org the packages have been deployed
	 * to that is an administrator holding the packaged permission sets, so a check that
	 * correctly answers "yes" reads as a broken gate. She is on the Standard User profile, never
	 * the running user's: in a customer org that installed for admins only, the System
	 * Administrator profile holds every BarnCRM custom permission.
	 */
	@NamespaceAccessible
	public static User priyaWithoutManageSettings() {
		Id standardProfileId = TestUsers.standardProfileId();
		User priya;
		// Built as well as inserted as an administrator: a test user on Minimum Access cannot
		// even set User.ProfileId ("Field is not writeable").
		System.runAs(currentUser()) {
			priya = newUser('priya');
			priya.ProfileId = standardProfileId;
			insert priya;
		}
		return priya;
	}

	/**
	 * The user setup object DML runs as, kept out of the same context as ordinary record DML:
	 * an administrator (`TestUsers.setupRunner`), since the test may be running as a test admin
	 * on Minimum Access, who cannot create users or permission sets.
	 */
	public static User currentUser() {
		return TestUsers.setupRunner();
	}

	private static User newUser(String alias) {
		String unique = alias + '.' + String.valueOf(System.now().getTime()) + Crypto.getRandomInteger();
		return new User(
			Alias = alias.left(8),
			Email = alias + '@example.invalid',
			EmailEncodingKey = 'UTF-8',
			FirstName = alias.capitalize(),
			LastName = 'Tester',
			LanguageLocaleKey = 'en_US',
			LocaleSidKey = 'en_US',
			ProfileId = UserInfo.getProfileId(),
			TimeZoneSidKey = 'America/New_York',
			Username = unique + '@example.invalid'
		);
	}
}

/**
 * Tests for NamespaceUtil (used by every packaged component that has
 * to name a tab, page, or page state parameter).
 *
 * The namespace is deferred, so the tests assert the shape of the answer rather than a
 * literal prefix: they have to keep passing on the day the namespace is registered.
 */
// runs-as: deploying user (pure logic: reads a class name, no DML or SOQL)
@IsTest(testFor='ApexClass:NamespaceUtil')
private class NamespaceUtilTest {
	@IsTest
	static void prefixIsEmptyOrEndsInADoubleUnderscore() {
		NamespaceUtil.cachedPrefix = null;

		String prefix = NamespaceUtil.prefix();

		System.assertNotEquals(null, prefix, 'There is always an answer, even if it is empty.');
		System.assert(
			String.isBlank(prefix) || prefix.endsWith('__'),
			'A prefix is either absent or ready to be put in front of a name: ' + prefix
		);
	}

	@IsTest
	static void qualifyPutsThePrefixInFront() {
		NamespaceUtil.cachedPrefix = 'example__';

		System.assertEquals(
			'example__BarnCRM_Settings',
			NamespaceUtil.qualify('BarnCRM_Settings'),
			'A packaged tab carries the package prefix.'
		);
	}

	@IsTest
	static void restPathCarriesTheNamespaceWhenThereIsOne() {
		NamespaceUtil.cachedPrefix = 'example__';

		Assert.areEqual(
			'/services/apexrest/example/barncrm/connector/v1/hook',
			NamespaceUtil.restPath('barncrm/connector/v1/hook'),
			'A managed resource is served under its namespace.'
		);
		Assert.areEqual(
			'/services/apexrest/example/barncrm/payments/v1/',
			NamespaceUtil.restPath('/barncrm/payments/v1/'),
			'A leading slash is not doubled and a trailing one is kept.'
		);
	}

	@IsTest
	static void restPathHasNoNamespaceWithoutOne() {
		NamespaceUtil.cachedPrefix = '';

		Assert.areEqual(
			'/services/apexrest/barncrm/connector/v1/hook',
			NamespaceUtil.restPath('barncrm/connector/v1/hook'),
			'An unmanaged resource is served straight under apexrest.'
		);
		Assert.areEqual(
			'/services/apexrest/other/barncrm/gifts/v1',
			NamespaceUtil.restPath('barncrm/gifts/v1', 'other'),
			'A namespace can be given for another org.'
		);
		Assert.areEqual(
			'/services/apexrest/barncrm/gifts/v1',
			NamespaceUtil.restPath('barncrm/gifts/v1', ' '),
			'A blank namespace means none.'
		);
	}

	@IsTest
	static void qualifyLeavesNamesAloneWithoutANamespace() {
		NamespaceUtil.cachedPrefix = '';

		System.assertEquals(
			'BarnCRM_Settings',
			NamespaceUtil.qualify('BarnCRM_Settings'),
			'With no namespace registered the name stands on its own.'
		);
		System.assertEquals(null, NamespaceUtil.qualify(null), 'Nothing qualifies to nothing.');
	}

	@IsTest
	static void stateKeysUseTheDefaultPrefixWhenThereIsNoNamespace() {
		NamespaceUtil.cachedPrefix = '';

		System.assertEquals(
			'c__section',
			NamespaceUtil.stateKey('section'),
			'Lightning namespaces page state, and an unmanaged package uses c__.'
		);
	}

	@IsTest
	static void stateKeysUseThePackagePrefixWhenThereIsOne() {
		NamespaceUtil.cachedPrefix = 'example__';

		System.assertEquals(
			'example__section',
			NamespaceUtil.stateKey('section'),
			'A managed package uses its own prefix on page state.'
		);
		System.assertEquals(null, NamespaceUtil.stateKey(null), 'Nothing keys to nothing.');
	}

	@IsTest
	static void tabNamesComeBackQualifiedByTheNameAsWritten() {
		NamespaceUtil.cachedPrefix = 'example__';

		Map<String, String> names = NamespaceUtil.tabApiNames(new List<String>{ 'Record_Finder', 'Super_Importer' });

		Assert.areEqual(
			'example__Record_Finder',
			names.get('Record_Finder'),
			'Lightning opens the tab by its qualified name.'
		);
		Assert.areEqual('example__Super_Importer', names.get('Super_Importer'), 'Every tab asked for is answered.');
		Assert.isTrue(NamespaceUtil.tabApiNames(null).isEmpty(), 'Nothing asked for, nothing answered.');
	}

	/** This package's prefix and another package's, kept apart from the names they go on. */
	private static final String OWN = 'barn__';
	private static final String OTHER = 'npsp__';

	/** A describe map standing in for an org, keyed the way the resolver looks names up. */
	private static void stubDescribe(String prefix, Map<String, Schema.SObjectType> objects) {
		NamespaceUtil.cachedPrefix = prefix;
		NamespaceUtil.describeOverride = objects;
		NamespaceUtil.typesByName.clear();
	}

	@IsTest
	static void fieldPrefersThisPackagesFieldThenTheNameAsWritten() {
		NamespaceUtil.cachedPrefix = OWN;
		Map<String, Schema.SObjectField> fields = new Map<String, Schema.SObjectField>{
			OWN + 'Amount__c' => Contact.LastName,
			'Amount__c' => Contact.FirstName,
			'Email' => Contact.Email
		};

		Assert.areEqual(Contact.LastName, NamespaceUtil.field(fields, 'Amount__c'), 'Own first');
		Assert.areEqual(Contact.Email, NamespaceUtil.field(fields, 'Email'), 'Standard as written');
		Assert.isNull(NamespaceUtil.field(fields, 'Missing__c'), 'Neither');
		Assert.isNull(NamespaceUtil.field(fields, ' '), 'No name');
	}

	@IsTest
	static void fieldLabelAndDescribeReadTheOrg() {
		Assert.areEqual(Contact.LastName, NamespaceUtil.field(Contact.SObjectType, 'lastname'), 'Any case');
		Assert.areEqual(
			Contact.LastName.getDescribe().getLabel(),
			NamespaceUtil.fieldLabel(Contact.SObjectType, 'LastName'),
			'Its label'
		);
		Assert.areEqual('No_Field__c', NamespaceUtil.fieldLabel(Contact.SObjectType, 'No_Field__c'), 'Name');
		Assert.areEqual('Contact', NamespaceUtil.describe('Contact').getName(), 'Described');
		Assert.isNull(NamespaceUtil.describe('No_Such_Barn_Object__c'), 'Null, not an exception');
	}

	@IsTest
	static void objectTypePrefersThisPackagesObjectOverEveryOther() {
		stubDescribe(
			OWN,
			new Map<String, Schema.SObjectType>{
				OTHER + 'address__c' => Contact.SObjectType,
				'address__c' => User.SObjectType,
				OWN + 'address__c' => Account.SObjectType
			}
		);

		Assert.areEqual(
			Account.SObjectType,
			NamespaceUtil.objectType('Address__c'),
			'The package\'s own object wins over the subscriber\'s and NPSP\'s'
		);
		Assert.areEqual(
			Account.SObjectType,
			NamespaceUtil.objectType(' ADDRESS__C '),
			'Capitals and spacing do not matter'
		);
	}

	@IsTest
	static void objectTypeNeverPicksAnotherPackagesObject() {
		stubDescribe(OWN, new Map<String, Schema.SObjectType>{ OTHER + 'address__c' => Contact.SObjectType });
		Assert.isNull(
			NamespaceUtil.objectType('Address__c'),
			'Under a namespace, NPSP\'s Address__c is not BarnCRM\'s'
		);

		stubDescribe('', new Map<String, Schema.SObjectType>{ OTHER + 'address__c' => Contact.SObjectType });
		Assert.isNull(
			NamespaceUtil.objectType('Address__c'),
			'Without a namespace, NPSP\'s Address__c is not BarnCRM\'s either'
		);
	}

	@IsTest
	static void objectTypeFallsBackToTheNameAsWritten() {
		stubDescribe(
			OWN,
			new Map<String, Schema.SObjectType>{
				'account' => Account.SObjectType,
				OTHER + 'thing__c' => Contact.SObjectType
			}
		);

		Assert.areEqual(
			Account.SObjectType,
			NamespaceUtil.objectType('Account'),
			'A standard object resolves by its own name'
		);
		Assert.areEqual(
			Contact.SObjectType,
			NamespaceUtil.objectType(OTHER + 'Thing__c'),
			'A name that already carries a prefix resolves as written'
		);
		Assert.isNull(NamespaceUtil.objectType(' '), 'A blank name resolves to nothing');
		Assert.isNull(NamespaceUtil.objectType('Missing__c'), 'An absent object stays null');
	}

	@IsTest
	static void packagedObjectTypeIgnoresTheSubscribersAndOtherPackagesObjects() {
		stubDescribe(
			OWN,
			new Map<String, Schema.SObjectType>{
				'fund__c' => Account.SObjectType,
				OTHER + 'fund__c' => Contact.SObjectType
			}
		);
		Assert.isNull(
			NamespaceUtil.packagedObjectType('Fund__c'),
			'Neither the subscriber\'s Fund__c nor another package\'s is BarnCRM\'s'
		);

		NamespaceUtil.describeOverride.put(OWN + 'fund__c', User.SObjectType);
		Assert.areEqual(
			User.SObjectType,
			NamespaceUtil.packagedObjectType('Fund__c'),
			'The package\'s own object is found by its prefixed name'
		);
		Assert.isNull(NamespaceUtil.packagedObjectType(null), 'Nothing resolves to nothing');
	}

	@IsTest
	static void objectTypeFindsARealObjectWithoutAStub() {
		NamespaceUtil.cachedPrefix = null;
		NamespaceUtil.typesByName.clear();

		Assert.areEqual(
			Account.SObjectType,
			NamespaceUtil.objectType('Account'),
			'The org\'s own describe answers when no stub is set'
		);
	}

	@IsTest
	static void theOrgDescribeIsReadOnceAndAStubStillWins() {
		NamespaceUtil.cachedPrefix = null;
		NamespaceUtil.typesByName.clear();
		NamespaceUtil.orgDescribe = null;

		Assert.areEqual(Contact.SObjectType, NamespaceUtil.objectType('Contact'), 'Read from the org');
		Assert.isNotNull(NamespaceUtil.orgDescribe, 'The describe is kept for the transaction');
		Map<String, Schema.SObjectType> kept = NamespaceUtil.orgDescribe;
		Assert.areEqual(Account.SObjectType, NamespaceUtil.objectType('Account'), 'A new name');
		Assert.isTrue(kept === NamespaceUtil.orgDescribe, 'The second name reuses the same describe');

		stubDescribe(OWN, new Map<String, Schema.SObjectType>{ 'account' => User.SObjectType });
		Assert.areEqual(
			User.SObjectType,
			NamespaceUtil.objectType('Account'),
			'A stub set after the org was read still answers first'
		);
	}

	/**
	 * The describe is filtered by the running user's licences, so a test that runs as
	 * someone else reads it afresh, and every class that asks gets the same map.
	 */
	@IsTest
	static void anotherRunningUserReadsTheDescribeAfresh() {
		User someoneElse = TestUsers.standardUser('Describe');
		NamespaceUtil.orgDescribe = null;

		Map<String, Schema.SObjectType> mine = NamespaceUtil.globalDescribe();
		Assert.isTrue(mine === NamespaceUtil.globalDescribe(), 'Kept for the transaction');
		Map<String, Schema.SObjectType> theirs;
		System.runAs(someoneElse) {
			theirs = NamespaceUtil.globalDescribe();
		}
		Map<String, Schema.SObjectType> mineAgain = NamespaceUtil.globalDescribe();

		Assert.isTrue(mine.containsKey('contact'), 'The org describe');
		Assert.isFalse(theirs === mine, 'Another running user reads it afresh');
		Assert.isTrue(theirs.containsKey('contact'), 'Their describe');
		Assert.isFalse(mineAgain === theirs, 'Back as the first user, read afresh again');
		Assert.isTrue(mineAgain === NamespaceUtil.globalDescribe(), 'And kept again while the user stays the same');
	}

	@IsTest
	static void aClassIsFoundByNameAndAMissingOneIsNull() {
		NamespaceUtil.cachedPrefix = null;

		Assert.areEqual(
			NamespaceUtil.class,
			NamespaceUtil.resolveType('NamespaceUtil'),
			'A packaged class is found by its bare name, whatever the namespace.'
		);
		Assert.isNull(
			NamespaceUtil.resolveType('NoSuchClassAnywhere'),
			'A module that is not installed resolves to nothing, not an error.'
		);
		Assert.isNull(NamespaceUtil.resolveType(''), 'A blank name resolves to nothing.');
	}

	@IsTest
	static void aClassIsStillFoundWhenThePrefixNamesNoInstalledNamespace() {
		NamespaceUtil.cachedPrefix = 'example__';

		Assert.areEqual(
			NamespaceUtil.class,
			NamespaceUtil.resolveType('NamespaceUtil'),
			'With no class under the prefix, the bare name is tried next.'
		);
	}

	@IsTest
	static void aPopulatedValueIsFoundByItsUnprefixedName() {
		NamespaceUtil.cachedPrefix = 'example__';
		String packaged = NamespaceUtil.qualify('Role__c');
		Map<String, Object> values = new Map<String, Object>{
			packaged => 'Head',
			'Role__c' => 'Subscriber',
			'Email' => 'a@example.org'
		};

		Assert.areEqual(packaged, NamespaceUtil.populatedKey(values, 'Role__c'), 'The package field first.');
		Assert.areEqual('Head', NamespaceUtil.populated(values, ' Role__c '), 'Its value.');
		Assert.areEqual('a@example.org', NamespaceUtil.populated(values, 'Email'), 'A standard field as written.');
		Assert.isNull(NamespaceUtil.populated(values, 'Phone'), 'An absent field reads as null.');
		Assert.isNull(NamespaceUtil.populated((Map<String, Object>) null, 'Email'), 'No map, no value.');

		NamespaceUtil.cachedPrefix = '';
		Assert.areEqual('Subscriber', NamespaceUtil.populated(values, 'Role__c'), 'With no namespace, as written.');
		Contact person = new Contact(LastName = 'Lee'); // factory-ok: never saved
		Assert.areEqual('Lee', NamespaceUtil.populated(person, 'LastName'), 'Read from a record.');
		Assert.isNull(NamespaceUtil.populated((SObject) null, 'LastName'), 'No record, no value.');
	}

	@IsTest
	static void textIsReadAsAnIdOnlyWhenItIsOne() {
		Id userId = UserInfo.getUserId();
		Assert.isNull(NamespaceUtil.idOf(null), 'Nothing typed, nothing read.');
		Assert.isNull(NamespaceUtil.idOf('  '), 'Blank is nothing.');
		Assert.isNull(NamespaceUtil.idOf('not-an-id'), 'Words are not an id.');
		Assert.areEqual(
			userId,
			NamespaceUtil.idOf(' ' + String.valueOf(userId).left(15) + ' '),
			'Trimmed, any length.'
		);
		Assert.areEqual(userId, NamespaceUtil.idOf(String.valueOf(userId), User.SObjectType), 'The expected object.');
		Assert.isNull(NamespaceUtil.idOf(String.valueOf(userId), Account.SObjectType), 'Another object is refused.');
	}
}

/**
 * A module publishes pages for its own records through Core, a host is found by name, and a
 * module that fails answers "no page". Core has no
 * module, so extensions are injected by class name, as modules register theirs.
 */
@IsTest(testFor='ApexClass:PublicPageExtensions')
private class PublicPageExtensionsTest {
	private static final String PAGES_CLASS = 'AccountPublicPage';

	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	/** Publishes a page for accounts and a list of kind `accounts`. */
	private class Publishing implements PublicPageExtension {
		public String kind() {
			return 'accounts';
		}

		public Boolean handles(Schema.SObjectType recordType) {
			return recordType == Account.SObjectType;
		}

		public Map<String, Object> page(Id recordId) {
			return new Map<String, Object>{
				'title' => 'Spring Gala',
				'signed' => PublicPageExtensions.isSignedRequest()
			};
		}

		public Map<String, Object> listPage() {
			return new Map<String, Object>{ 'title' => 'Our Events' };
		}
	}

	/** Publishes account pages that take a payment. */
	private class Charging implements PublicPageExtension, PublicCheckoutExtension {
		public String kind() {
			return 'accounts';
		}

		public Boolean handles(Schema.SObjectType recordType) {
			return recordType == Account.SObjectType;
		}

		public Map<String, Object> page(Id recordId) {
			return new Map<String, Object>{ 'title' => 'Give' };
		}

		public Map<String, Object> listPage() {
			return new Map<String, Object>{ 'title' => 'Ways to Give' };
		}

		public Map<String, Object> startCheckout(Id recordId, Map<String, Object> answers, String returnUrl) {
			String amount = String.valueOf(answers.get('amount'));
			return new Map<String, Object>{ 'checkoutUrl' => returnUrl + '#' + amount };
		}
	}

	@IsTest
	static void onlyAModuleThatChargesStartsACheckout() {
		System.runAs(TestUsers.admin()) {
			Id recordId = accountId();
			register(new Publishing());
			Map<String, Object> none = PublicPageExtensions.startCheckout(
				recordId,
				new Map<String, Object>{ 'amount' => 25 },
				'https://example.org/page'
			);
			register(new Charging());
			Map<String, Object> started = PublicPageExtensions.startCheckout(
				recordId,
				new Map<String, Object>{ 'amount' => 25 },
				'https://example.org/page'
			);

			Assert.isNull(none, 'A page that takes no payment starts nothing');
			Assert.areEqual(
				'https://example.org/page#25',
				started.get('checkoutUrl'),
				'The module was given the answers and the return address'
			);
			Assert.isNull(
				PublicPageExtensions.startCheckout(UserInfo.getUserId(), null, null),
				'No module publishes users'
			);
			Assert.isNull(PublicPageExtensions.startCheckout(null, null, null), 'No record');
		}
	}

	/** Fails on every page, as a module with a bug might. */
	private class Failing implements PublicPageExtension {
		public String kind() {
			return 'accounts';
		}

		public Boolean handles(Schema.SObjectType recordType) {
			return true;
		}

		public Map<String, Object> page(Id recordId) {
			throw new System.TypeException('Cannot tell');
		}

		public Map<String, Object> listPage() {
			throw new System.TypeException('Cannot tell');
		}
	}

	private static void register(PublicPageExtension extension) {
		ModuleExtensions.stubForTest(PublicPageExtension.class, PAGES_CLASS, extension, true);
	}

	private static Id accountId() {
		Account record = TestDataFactory.organization(new Account(Name = 'Spring Gala Venue'));
		insert as user record;
		return record.Id;
	}

	@IsTest
	static void theModuleServesItsPageAndList() {
		System.runAs(TestUsers.admin()) {
			register(new Publishing());
			Id recordId = accountId();

			Assert.areEqual('Spring Gala', PublicPageExtensions.page(recordId).get('title'));
			Assert.areEqual('Our Events', PublicPageExtensions.listPage('Accounts').get('title'));
			Assert.isNull(PublicPageExtensions.listPage('volunteers'), 'No such kind');
			Assert.isNull(PublicPageExtensions.listPage(' '), 'No kind asked for');
			Assert.isNull(PublicPageExtensions.page(null), 'No record asked for');
			Assert.isNull(PublicPageExtensions.page(UserInfo.getUserId()), 'Not handled');
		}
	}

	@IsTest
	static void theModuleIsToldWhetherTheHostCheckedASignedClaim() {
		System.runAs(TestUsers.admin()) {
			register(new Publishing());
			Id recordId = accountId();

			Assert.isFalse((Boolean) PublicPageExtensions.page(recordId).get('signed'), 'Plain address');
			Assert.isTrue((Boolean) PublicPageExtensions.page(recordId, true).get('signed'), 'Signed');
			Assert.isFalse(PublicPageExtensions.isSignedRequest(), 'Only while the page is built');
		}
	}

	@IsTest
	static void aModuleTurnedOffServesNoPageListOrCheckout() {
		System.runAs(TestUsers.admin()) {
			register(new Charging());
			Id recordId = accountId();
			Map<String, Object> answers = new Map<String, Object>{ 'amount' => 25 };
			TestDataFactory.putSetting('Modules_Turned_Off__c', PAGES_CLASS);

			Assert.isNull(PublicPageExtensions.page(recordId), 'A module turned off shows no page');
			Assert.isNull(PublicPageExtensions.listPage('accounts'), 'Nor its list');
			Assert.isNull(
				PublicPageExtensions.startCheckout(recordId, answers, 'https://example.org/page'),
				'Nor starts a checkout'
			);

			TestDataFactory.putSetting('Modules_Turned_Off__c', null);
			Assert.areEqual('Give', PublicPageExtensions.page(recordId).get('title'), 'Turned on, it serves again');
			Assert.isNotNull(PublicPageExtensions.listPage('accounts'), 'Its list too');
			Assert.isNotNull(
				PublicPageExtensions.startCheckout(recordId, answers, 'https://example.org/page'),
				'And takes payments again'
			);
		}
	}

	@IsTest
	static void aFailingModuleAnswersNoPage() {
		System.runAs(TestUsers.admin()) {
			register(new Failing());

			Assert.isNull(PublicPageExtensions.page(accountId()), 'No page, no detail');
			Assert.isNull(PublicPageExtensions.listPage('accounts'), 'No list, no detail');
		}
	}

	@IsTest
	static void aModuleThatIsNotInstalledIsAbsent() {
		System.runAs(TestUsers.admin()) {
			ModuleExtensions.catalogOverride = new List<BarnCRM_Module__mdt>{
				new BarnCRM_Module__mdt(
					DeveloperName = 'Example',
					Extensions__c = 'PublicPageExtension: NoSuchPublicPageClass, PublicPageExtensions'
				)
			};

			Assert.isNull(PublicPageExtensions.page(accountId()), 'Nothing installed');
			PublicPageExtensions.hostForTest = false;
			Assert.isFalse(PublicPageExtensions.hostInstalled(), 'No host');
			PublicPageExtensions.hostForTest = null;
			Assert.isNotNull(PublicPageExtensions.hostInstalled(), 'Resolved by name');
		}
	}
}

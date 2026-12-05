/**
 * A module attaches a form to its own records and hears about each processed submission, and a
 * module that fails never stops the form. Core has
 * no module, so extensions are injected by class name, as modules register theirs.
 */
@IsTest(testFor='ApexClass:FormAttachmentExtensions')
private class FormAttachmentExtensionsTest {
	private static final String EVENTS_CLASS = 'EventsFormAttachmentExtension';
	private static final String BROKEN_CLASS = 'BrokenFormAttachmentExtension';

	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	/** Takes forms on accounts, attaches one form to every account and keeps what it hears. */
	private class Recording implements FormAttachmentExtension {
		Id formId;
		List<FormSubmissionReceipt> heard = new List<FormSubmissionReceipt>();

		Recording(Id formId) {
			this.formId = formId;
		}

		public Boolean handles(Schema.SObjectType contextType) {
			return contextType == Account.SObjectType;
		}

		public Id formFor(Id contextRecordId) {
			return formId;
		}

		public Boolean signedClaim(Id contextRecordId) {
			return true;
		}

		public void received(FormSubmissionReceipt receipt) {
			heard.add(receipt);
		}
	}

	/** Writes a record, then fails, as a module with a bug might. */
	private class Failing implements FormAttachmentExtension {
		public Boolean handles(Schema.SObjectType contextType) {
			return true;
		}

		public Id formFor(Id contextRecordId) {
			throw new System.TypeException('Cannot tell');
		}

		public Boolean signedClaim(Id contextRecordId) {
			throw new System.TypeException('Cannot tell');
		}

		public void received(FormSubmissionReceipt receipt) {
			insert as user TestDataFactory.organization(new Account(Name = 'Written Before The Failure'));
			throw new System.TypeException('The module refused it');
		}
	}

	/** Cannot say which records it takes, as a module with a bug might. */
	private class Confused implements FormAttachmentExtension {
		public Boolean handles(Schema.SObjectType contextType) {
			throw new System.TypeException('Cannot tell');
		}

		public Id formFor(Id contextRecordId) {
			return contextRecordId;
		}

		public Boolean signedClaim(Id contextRecordId) {
			return true;
		}

		public void received(FormSubmissionReceipt receipt) {
			throw new System.TypeException('Never asked');
		}
	}

	private static void register(Map<String, FormAttachmentExtension> byName) {
		for (String name : byName.keySet()) {
			ModuleExtensions.stubForTest(FormAttachmentExtension.class, name, byName.get(name), true);
		}
	}

	private static Account context() {
		Account record = TestDataFactory.organization(new Account(Name = 'Spring Gala'));
		insert as user record;
		return record;
	}

	@IsTest
	static void theModuleNamesTheFormAndHearsTheSubmission() {
		System.runAs(TestUsers.admin()) {
			Account gala = context();
			// Any record identifier stands for the form: Core never reads it.
			Recording events = new Recording(gala.Id);
			register(new Map<String, FormAttachmentExtension>{ EVENTS_CLASS => (FormAttachmentExtension) events });

			FormSubmissionReceipt receipt = new FormSubmissionReceipt();
			receipt.contextRecordId = gala.Id;
			receipt.answers.put('email', 'pat@example.org');
			List<String> failures = FormAttachmentExtensions.notify(receipt);

			Assert.areEqual(gala.Id, FormAttachmentExtensions.formFor(gala.Id), 'The form it attached');
			Assert.isTrue(failures.isEmpty(), 'Nothing failed');
			Assert.areEqual(1, events.heard.size(), 'The module heard the submission once');
			Assert.areEqual('pat@example.org', events.heard[0].answers.get('email'), 'With its answers');
			Assert.isNull(FormAttachmentExtensions.formFor(null), 'No record, no form');
			Assert.isTrue(
				FormAttachmentExtensions.notify(new FormSubmissionReceipt()).isEmpty(),
				'A submission filled from no record goes to no module'
			);
		}
	}

	@IsTest
	static void aFailingModuleIsRolledBackLoggedAndReported() {
		System.runAs(TestUsers.admin()) {
			Account gala = context();
			Recording events = new Recording(null);
			register(
				new Map<String, FormAttachmentExtension>{
					BROKEN_CLASS => (FormAttachmentExtension) new Failing(),
					EVENTS_CLASS => (FormAttachmentExtension) events
				}
			);

			FormSubmissionReceipt receipt = new FormSubmissionReceipt();
			receipt.contextRecordId = gala.Id;
			Test.startTest();
			List<String> failures = FormAttachmentExtensions.notify(receipt);
			Id found = FormAttachmentExtensions.formFor(gala.Id);
			Test.stopTest();

			Assert.areEqual(new List<String>{ 'The module refused it' }, failures, 'Reported');
			Assert.areEqual(1, events.heard.size(), 'The other module still heard it');
			Assert.areEqual(
				0,
				[
					SELECT COUNT()
					FROM Account
					WHERE Name = 'Written Before The Failure'
					WITH USER_MODE
				],
				'What the failing module wrote was rolled back'
			);
			Assert.isNull(found, 'A failing lookup finds nothing');
		}
		Assert.areEqual(
			2,
			[
				SELECT COUNT()
				FROM Error_Log__c
				WHERE Context__c IN ('FormAttachmentExtensions.notify', 'FormAttachmentExtensions.formFor')
				WITH SYSTEM_MODE
			],
			'Both failures are in the Error Log'
		);
	}

	/**
	 * A public link to a record needs a signed claim when a module taking the record asks for
	 * one, and when a module cannot tell, which is the safe side (EV-18).
	 */
	@IsTest
	static void aSignedClaimIsRequiredWhenAModuleAsksOrCannotTell() {
		System.runAs(TestUsers.admin()) {
			// Only compared and handed to the modules, never queried.
			Id gala = FakeIds.of(Account.SObjectType, 1);
			Id person = FakeIds.of(Contact.SObjectType, 1);
			Assert.isFalse(FormAttachmentExtensions.signedClaimRequired(null), 'No record, no claim');
			register(
				new Map<String, FormAttachmentExtension>{
					EVENTS_CLASS => (FormAttachmentExtension) new Recording(null)
				}
			);
			Assert.isTrue(FormAttachmentExtensions.signedClaimRequired(gala), 'The module asks on its records');
			Assert.isFalse(FormAttachmentExtensions.signedClaimRequired(person), 'A record no module takes needs none');

			register(
				new Map<String, FormAttachmentExtension>{ BROKEN_CLASS => (FormAttachmentExtension) new Failing() }
			);
			Test.startTest();
			Boolean whenUnsure = FormAttachmentExtensions.signedClaimRequired(person);
			Test.stopTest();

			Assert.isTrue(whenUnsure, 'A module that cannot tell is taken as asking');
		}
		Assert.areEqual(
			1,
			[
				SELECT COUNT()
				FROM Error_Log__c
				WHERE Context__c = 'FormAttachmentExtensions.signedClaimRequired'
				WITH SYSTEM_MODE
			],
			'Its failure is in the Error Log'
		);
	}

	/** A module that cannot say which records it takes is left out and logged; the others answer. */
	@IsTest
	static void aModuleThatCannotSayWhatItTakesIsLeftOut() {
		System.runAs(TestUsers.admin()) {
			// Only compared and handed to the modules, never queried.
			Id gala = FakeIds.of(Account.SObjectType, 2);
			Id form = FakeIds.of(Account.SObjectType, 3);
			register(
				new Map<String, FormAttachmentExtension>{
					BROKEN_CLASS => (FormAttachmentExtension) new Confused(),
					EVENTS_CLASS => (FormAttachmentExtension) new Recording(form)
				}
			);

			Test.startTest();
			Id found = FormAttachmentExtensions.formFor(gala);
			Test.stopTest();

			Assert.areEqual(form, found, 'The other module still names its form');
		}
		Assert.areEqual(
			1,
			[
				SELECT COUNT()
				FROM Error_Log__c
				WHERE Context__c = 'FormAttachmentExtensions.handling'
				WITH SYSTEM_MODE
			],
			'Its failure is in the Error Log'
		);
	}

	@IsTest
	static void aClassThatIsNotAnInstalledExtensionIsAbsent() {
		System.runAs(TestUsers.admin()) {
			for (
				String name : new List<String>{
					'NoSuchClassAnywhere',
					'ExtensionFakeNotAnExtension',
					'ExtensionFakeUnbuildable'
				}
			) {
				ModuleExtensions.catalogOverride = new List<BarnCRM_Module__mdt>{
					new BarnCRM_Module__mdt(
						DeveloperName = 'Example',
						Extensions__c = 'FormAttachmentExtension: ' + name
					)
				};
				Assert.isTrue(FormAttachmentExtensions.installed().isEmpty(), name + ' is absent');
			}
		}
	}
}

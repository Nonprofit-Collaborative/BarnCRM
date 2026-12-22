/**
 * The Form Runner offers published forms, opens the one given or the one a module attached to
 * the record, and sends answers through the submit service.
 */
@IsTest(testFor='ApexClass:FormRunnerController')
private class FormRunnerControllerTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith(FormsTestData.ADMIN);
	}

	@IsTest
	static void opensTheFormGivenOrAttached() {
		System.runAs(TestUsers.adminWith(FormsTestData.ADMIN)) {
			Form__c form = FormsTestData.volunteerInterest();
			Account gala = AccountKindsTestData.organization('Zzform Gala');
			insert as user gala;
			FormsTestModule.register();
			FormsTestModule.attachedFormId = form.Id;

			FormRunnerController.FormView given = FormRunnerController.getForm(form.Id, null);
			FormRunnerController.FormView attached = FormRunnerController.getForm(null, gala.Id);

			Assert.areEqual(1, given.version, 'Its published version');
			Assert.isTrue(given.definition.contains('"schemaVersion":1'), 'With its definition');
			Assert.isTrue(given.canSubmit, 'The admin may send answers');
			Assert.areEqual(form.Id, attached.formId, 'The form the module attached');
			Assert.areEqual(gala.Id, attached.contextRecordId, 'Filled from the record');
			Assert.isNull(FormRunnerController.getForm(null, null), 'Nothing given, nothing open');
		}
	}

	@IsTest
	static void sendsAnswersAndExplainsARefusal() {
		System.runAs(TestUsers.adminWith(FormsTestData.ADMIN)) {
			Form__c form = FormsTestData.volunteerInterest();
			Form__c draft = new Form__c(Name = 'Draft', Status__c = 'Draft');
			insert as user draft;

			Test.startTest();
			FormSubmitService.Result result = FormRunnerController.submit(
				form.Id,
				'{"last":"Zzrunner","email":"zz.runner@example.org"}',
				null,
				null
			);
			Test.stopTest();

			Assert.areEqual(FormSubmitService.PROCESSED, result.status, 'Processed: ' + result.message);
			Assert.areEqual(
				FormSubmitService.INVALID,
				FormRunnerController.submit(form.Id, '', null, null).status,
				'No answers: the last name is required'
			);
			try {
				FormRunnerController.submit(draft.Id, '{}', null, null);
				Assert.fail('A draft is refused');
			} catch (AuraHandledException expected) {
				Assert.isTrue(String.isNotBlank(expected.getMessage()), 'In plain words');
			}
		}
	}

	private static Form__c madeByTheAdministrator() {
		Form__c form;
		System.runAs(TestUsers.adminWith(FormsTestData.ADMIN)) {
			form = FormsTestData.volunteerInterest();
		}
		return form;
	}

	@IsTest
	static void formsStaffSendAnswersThatBecomeAPerson() {
		Form__c form = madeByTheAdministrator();
		User staff = TestDataFactory.createUser(
			'RunnerStaff',
			new List<String>{ 'BarnCRM_Staff', 'Form_Builder_Staff' }
		);
		System.runAs(staff) {
			Test.startTest();
			FormRunnerController.FormView view = FormRunnerController.getForm(form.Id, null);
			FormSubmitService.Result result = FormRunnerController.submit(
				form.Id,
				'{"last":"Zzstaffsent","email":"zz.staffsent@example.org"}',
				null,
				null
			);
			Test.stopTest();

			Assert.isTrue(view.canSubmit, 'Staff may send answers');
			Assert.areEqual(FormSubmitService.PROCESSED, result.status, 'Processed: ' + result.message);
			Assert.areEqual(
				1,
				[SELECT COUNT() FROM Contact WHERE LastName = 'Zzstaffsent' WITH USER_MODE],
				'The person was added'
			);
		}
	}

	@IsTest
	static void aFormsReaderOpensAFormAndSendsNothing() {
		Form__c form = madeByTheAdministrator();
		User reader = TestUsers.standardUserWith(
			'RunnerReader',
			new List<String>{ 'BarnCRM_Read_Only', 'Form_Builder_Read_Only' }
		);
		FormRunnerController.FormView view;
		String message;

		Test.startTest();
		System.runAs(reader) {
			view = FormRunnerController.getForm(form.Id, null);
			try {
				FormRunnerController.submit(form.Id, '{"last":"Zzreadersent"}', null, null);
			} catch (AuraHandledException refused) {
				message = refused.getMessage();
			}
		}
		Test.stopTest();

		Assert.areEqual(1, view.version, 'A reader sees the published form');
		Assert.isFalse(view.canSubmit, 'And is offered no Send button');
		Assert.isTrue(String.isNotBlank(message), 'Sending is refused in words');
		System.runAs(TestUsers.adminWith(FormsTestData.ADMIN)) {
			Assert.areEqual(0, [SELECT COUNT() FROM Form_Submission__c WITH USER_MODE], 'No submission is stored');
			Assert.areEqual(
				0,
				[SELECT COUNT() FROM Contact WHERE LastName = 'Zzreadersent' WITH USER_MODE],
				'And no person'
			);
		}
	}
}

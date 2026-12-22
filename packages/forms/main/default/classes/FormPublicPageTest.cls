/**
 * A module's public page, such as an event's, is served on the Site page and the REST API with
 * its form only while that form is published and public; otherwise the page shows no form and
 * the module's offline message. A record no module publishes has no page (6 and 7).
 */
@IsTest(testFor='ApexClass:FormIntakeService, ApexClass:FormPublicController, ApexClass:FormPublicRest')
private class FormPublicPageTest {
	/** Stands a module's pages in as the only public page extension. */
	private static void useForTest(PublicPageExtension extension) {
		ModuleExtensions.stubForTest(PublicPageExtension.class, 'Test', extension, true);
	}

	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith(FormsTestData.ADMIN);
	}

	private static User admin() {
		return TestUsers.adminWith(FormsTestData.ADMIN);
	}

	/** Publishes a page for accounts, naming a form, with registration open. */
	private class EventLikePage implements PublicPageExtension {
		Id formId;

		EventLikePage(Id formId) {
			this.formId = formId;
		}

		public String kind() {
			return 'events';
		}

		public Boolean handles(Schema.SObjectType recordType) {
			return recordType == Account.SObjectType;
		}

		public Map<String, Object> page(Id recordId) {
			return new Map<String, Object>{
				'title' => 'Spring Gala',
				'registration' => 'Open',
				'formId' => formId,
				'message' => 'Register below.',
				'offlineMessage' => 'Not taken online.',
				'signed' => PublicPageExtensions.isSignedRequest()
			};
		}

		public Map<String, Object> listPage() {
			return new Map<String, Object>{ 'title' => 'Upcoming Events', 'items' => new List<Object>() };
		}
	}

	/** A module whose page and list carry a value that cannot be sent as JSON. */
	private class UnsendablePage implements PublicPageExtension {
		public String kind() {
			return 'events';
		}

		public Boolean handles(Schema.SObjectType recordType) {
			return recordType == Account.SObjectType;
		}

		public Map<String, Object> page(Id recordId) {
			return new Map<String, Object>{
				'title' => 'Spring Gala',
				'registration' => 'None',
				'detail' => Account.SObjectType
			};
		}

		public Map<String, Object> listPage() {
			return new Map<String, Object>{ 'detail' => Account.SObjectType };
		}
	}

	private static Id venue() {
		Account record = TestDataFactory.organization(new Account(Name = 'Grange Hall'));
		insert as user record;
		return record.Id;
	}

	private static Map<String, Object> parsed(String body) {
		return (Map<String, Object>) JSON.deserializeUntyped(body);
	}

	@IsTest
	static void aPublicFormIsShownOnThePage() {
		System.runAs(admin()) {
			Form__c form = FormsTestData.publicVolunteerInterest(50);
			useForTest(new EventLikePage(form.Id));

			Map<String, Object> page = parsed(FormPublicController.getPage(venue()));

			Assert.areEqual('Spring Gala', page.get('title'));
			Assert.areEqual(String.valueOf(form.Id), page.get('formId'), 'The form is shown');
			Assert.areEqual('Open', page.get('registration'));
			Assert.isFalse(page.containsKey('offlineMessage'), 'Used by Forms only');
		}
	}

	/** A page for a person's own record is told the claim was checked, and only when right. */
	@IsTest
	static void aSignedAddressIsCheckedBeforeThePageIsTold() {
		System.runAs(admin()) {
			Form__c form = FormsTestData.publicVolunteerInterest(50);
			useForTest(new EventLikePage(form.Id));
			FormsTestModule.register();
			FormsTestModule.signed = true;
			FormsTestModule.attachedFormId = form.Id;
			Id recordId = venue();
			String claim = FormIntakeService.claimFor(form.Id, recordId);

			Map<String, Object> right = parsed(FormPublicController.getPage(recordId + '.' + claim));
			Map<String, Object> wrong = parsed(FormPublicController.getPage(recordId + '.' + claim.reverse()));
			Map<String, Object> plain = parsed(FormPublicController.getPage(recordId));

			Assert.isTrue((Boolean) right.get('signed'), 'The right claim');
			Assert.isFalse((Boolean) wrong.get('signed'), 'A wrong claim');
			Assert.isFalse((Boolean) plain.get('signed'), 'No claim');
		}
	}

	/** A right claim past Days a Personal Link Works shows only that the link expired. */
	@IsTest
	static void aSignedAddressPastItsDaysSaysTheLinkExpired() {
		System.runAs(admin()) {
			Form__c form = FormsTestData.publicVolunteerInterest(50);
			useForTest(new EventLikePage(form.Id));
			FormsTestModule.register();
			FormsTestModule.signed = true;
			FormsTestModule.attachedFormId = form.Id;
			Id recordId = venue();
			String claim = FormIntakeService.claimFor(form.Id, recordId);
			FormIntakeService.clockShiftMs = 29L * 24 * 60 * 60 * 1000;
			Assert.isTrue(
				(Boolean) parsed(FormPublicController.getPage(recordId + '.' + claim)).get('signed'),
				'Day 29'
			);

			FormIntakeService.clockShiftMs = 31L * 24 * 60 * 60 * 1000;
			Map<String, Object> old = parsed(FormPublicController.getPage(recordId + '.' + claim));
			FormIntakeService.PublicForm opened = FormPublicController.getForm(form.Id, null, recordId + '.' + claim);
			Map<String, Object> forged = parsed(FormPublicController.getPage(recordId + '.' + claim.reverse()));

			Assert.areEqual(new Map<String, Object>{ 'linkExpired' => true }, old, 'Day 31: nothing but that');
			Assert.isTrue(opened.linkExpired, 'Its form says so too');
			Assert.isNull(opened.definition, 'And shows no questions');
			Assert.isFalse((Boolean) forged.get('signed'), 'A wrong claim is not told it expired');
			Assert.isFalse(forged.containsKey('linkExpired'), 'Nor marked expired');
		}
	}

	@IsTest
	static void aFormThatIsNotPublicIsNotShown() {
		System.runAs(admin()) {
			Form__c form = FormsTestData.volunteerInterest();
			useForTest(new EventLikePage(form.Id));

			Map<String, Object> page = parsed(FormIntakeService.publicPage(venue()));

			Assert.isNull(page.get('formId'), 'Not public: no form');
			Assert.areEqual('None', page.get('registration'));
			Assert.areEqual('Not taken online.', page.get('message'));
			Assert.isNull(FormPublicController.getPage('not an id'), 'No such record');
			Assert.isNull(FormPublicController.getPage(UserInfo.getUserId()), 'Not published');
		}
	}

	@IsTest
	static void aPageThatCannotBeSentFailsWithThePublicMessageAndIsLogged() {
		System.runAs(admin()) {
			useForTest(new UnsendablePage());
			Id recordId = venue();
			List<String> said = new List<String>();

			Test.startTest();
			try {
				FormPublicController.getPage(recordId);
			} catch (AuraHandledException e) {
				said.add(e.getMessage());
			}
			try {
				FormPublicController.listPages('events');
			} catch (AuraHandledException e) {
				said.add(e.getMessage());
			}
			Test.stopTest();

			String message = BarnHelp.text('Forms', 'Forms_Public_Failed');
			Assert.areEqual(new List<String>{ message, message }, said, 'Nothing internal shown');
			Assert.areEqual(
				2,
				[
					SELECT COUNT()
					FROM Error_Log__c
					WHERE Context__c LIKE 'FormPublicController.%'
				],
				'Each failure is logged for the admin'
			);
		}
	}

	@IsTest
	static void aFormLinkThatNamesNoFormShowsNothing() {
		System.runAs(admin()) {
			Assert.isNull(FormPublicController.getForm('not an id', null, null), 'Not an id');
			Assert.isNull(FormPublicController.getForm(UserInfo.getUserId(), null, null), 'An id, but not a form');
		}
	}

	@IsTest
	static void theApiServesThePageAndTheList() {
		System.runAs(admin()) {
			Form__c form = FormsTestData.publicVolunteerInterest(50);
			useForTest(new EventLikePage(form.Id));
			Id recordId = venue();
			RestContext.request = new RestRequest();
			RestContext.response = new RestResponse();
			RestContext.request.requestURI = '/barncrm/forms/v1/pages/' + recordId;
			FormPublicRest.getForm();
			Assert.areEqual(200, RestContext.response.statusCode, 'The page is served');
			Assert.areEqual(
				String.valueOf(form.Id),
				parsed(RestContext.response.responseBody.toString()).get('formId')
			);

			RestContext.response = new RestResponse();
			RestContext.request.requestURI = '/barncrm/forms/v1/pages';
			RestContext.request.addParameter('kind', 'events');
			FormPublicRest.getForm();
			Assert.areEqual(200, RestContext.response.statusCode, 'The list is served');
			Assert.areEqual('Upcoming Events', parsed(RestContext.response.responseBody.toString()).get('title'));
			Assert.isNotNull(FormPublicController.listPages('events'));

			RestContext.response = new RestResponse();
			RestContext.request.addParameter('kind', 'volunteers');
			FormPublicRest.getForm();
			Assert.areEqual(404, RestContext.response.statusCode, 'No such list');
		}
	}

	/** The checkouts the charging page was asked to start. */
	private static Integer checkoutsStarted = 0;

	/** A page that takes a payment, or fails to start one. */
	private class ChargingPage implements PublicPageExtension, PublicCheckoutExtension {
		Boolean fail;
		/** Asks the processor over HTTP first, as Giving, Events and Memberships do. */
		Boolean callOut = false;

		ChargingPage(Boolean fail) {
			this.fail = fail;
		}

		public String kind() {
			return 'appeals';
		}

		public Boolean handles(Schema.SObjectType recordType) {
			return recordType == Account.SObjectType;
		}

		public Map<String, Object> page(Id recordId) {
			return new Map<String, Object>{ 'title' => 'Give' };
		}

		public Map<String, Object> listPage() {
			return null;
		}

		public Map<String, Object> startCheckout(Id recordId, Map<String, Object> answers, String returnUrl) {
			checkoutsStarted++;
			if (fail) {
				throw new CalloutException('The processor did not answer');
			}
			if (callOut) {
				HttpRequest request = new HttpRequest();
				request.setEndpoint('https://checkout.example.com/sessions');
				request.setMethod('POST');
				new Http().send(request);
			}
			return new Map<String, Object>{
				'paymentId' => 'pay-123',
				'checkoutUrl' => 'https://checkout.example.com/pay/123'
			};
		}
	}

	private static Map<String, Object> donor() {
		return new Map<String, Object>{
			'first' => 'Dana',
			'last' => 'Zzdonor',
			'email' => 'dana.zzdonor@example.org',
			'postal' => '54321'
		};
	}

	/** The record's module attaches this form to it, as Giving does an appeal's donation form. */
	private static void attach(Id formId) {
		FormsTestModule.register();
		FormsTestModule.attachedFormId = formId;
	}

	private static FormIntakeService.Receipt sendFromPage(Form__c form, Boolean fail) {
		attach(form.Id);
		useForTest(new ChargingPage(fail));
		FormIntakeService.actAsGuest = true;
		String ticket = FormIntakeService.load(form.Id).ticket;
		FormIntakeService.clockShiftMs = 10000;
		return FormIntakeService.submit(ticket, donor(), null, venue(), null, null);
	}

	@IsTest
	static void aPageThatChargesSendsThePersonToCheckoutAndKeepsThePayment() {
		System.runAs(admin()) {
			FormIntakeService.Receipt receipt = sendFromPage(FormsTestData.publicVolunteerInterest(50), false);

			Assert.areEqual(FormIntakeService.RECEIVED, receipt.status, 'Stored');
			Assert.areEqual('https://checkout.example.com/pay/123', receipt.checkoutUrl);
			Form_Submission__c stored = [
				SELECT Answers__c
				FROM Form_Submission__c
				WITH USER_MODE
				LIMIT 1
			];
			Assert.areEqual(
				'pay-123',
				((Map<String, Object>) JSON.deserializeUntyped(stored.Answers__c)).get(FormIntakeService.PAYMENT_KEY),
				'The payment is kept with the answers'
			);
		}
	}

	/** The processor's answer to a checkout callout. */
	private class ProcessorAnswers implements HttpCalloutMock {
		public HttpResponse respond(HttpRequest request) {
			HttpResponse response = new HttpResponse();
			response.setStatusCode(200);
			response.setBody('{}');
			return response;
		}
	}

	/** The API takes a payment too: nothing is held open before the module's processor callout. */
	@IsTest
	static void theApiSendsThePersonToCheckoutAfterTheProcessorCallout() {
		System.runAs(admin()) {
			Form__c form = FormsTestData.publicVolunteerInterest(50);
			attach(form.Id);
			ChargingPage page = new ChargingPage(false);
			page.callOut = true;
			useForTest(page);
			FormIntakeService.actAsGuest = true;
			String ticket = FormIntakeService.load(form.Id).ticket;
			Id recordId = venue();
			FormIntakeService.clockShiftMs = 10000;
			RestContext.request = new RestRequest();
			RestContext.response = new RestResponse();
			RestContext.request.requestURI = '/barncrm/forms/v1/' + form.Id;
			RestContext.request.requestBody = Blob.valueOf(
				JSON.serialize(
					new Map<String, Object>{ 'ticket' => ticket, 'answers' => donor(), 'contextRecordId' => recordId }
				)
			);
			Test.setMock(HttpCalloutMock.class, new ProcessorAnswers());

			Test.startTest();
			FormPublicRest.submit();
			Test.stopTest();

			Map<String, Object> answer = parsed(RestContext.response.responseBody.toString());
			Assert.areEqual(FormIntakeService.RECEIVED, answer.get('status'), 'Stored after the callout');
			Assert.areEqual('https://checkout.example.com/pay/123', answer.get('checkoutUrl'));
			Assert.areEqual(1, [SELECT COUNT() FROM Form_Submission__c WITH USER_MODE], 'One submission');
		}
	}

	/** Another form's answers sent with a page's record start no payment; processing holds them. */
	@IsTest
	static void anotherFormSentWithAPageRecordStartsNoCheckout() {
		System.runAs(admin()) {
			Form__c donation = FormsTestData.publicVolunteerInterest(50);
			Form__c other = FormsTestData.publicVolunteerInterest(50);
			attach(donation.Id);
			useForTest(new ChargingPage(false));
			FormIntakeService.actAsGuest = true;
			String ticket = FormIntakeService.load(other.Id).ticket;
			FormIntakeService.clockShiftMs = 10000;

			FormIntakeService.Receipt receipt = FormIntakeService.submit(ticket, donor(), null, venue(), null, null);

			Assert.areEqual(0, checkoutsStarted, 'No payment is started for the wrong form');
			Assert.isNull(receipt.checkoutUrl, 'No checkout');
			Assert.areEqual(FormIntakeService.RECEIVED, receipt.status, 'Stored, to be held for review');
		}
	}

	@IsTest
	static void aCheckoutThatFailsStoresNothing() {
		System.runAs(admin()) {
			FormIntakeService.Receipt receipt = sendFromPage(FormsTestData.publicVolunteerInterest(50), true);

			Assert.areEqual(FormIntakeService.FAILED, receipt.status, 'Asked to try again');
			Assert.isNull(receipt.checkoutUrl, 'No checkout');
			Assert.areEqual(0, [SELECT COUNT() FROM Form_Submission__c WITH USER_MODE], 'Nothing was stored');
		}
	}

	@IsTest
	static void aVisitorWhoMayReadNoRecordUsesThePublicPage() {
		Form__c open;
		Form__c internal;
		System.runAs(admin()) {
			open = FormsTestData.publicVolunteerInterest(50);
			internal = FormsTestData.volunteerInterest();
		}
		User visitor = TestUsers.minimumAccessUserWith('PageVisitor', new List<String>{ 'Form_Builder_Public_Guest' });
		FormIntakeService.PublicForm shown;
		FormIntakeService.PublicForm hidden;
		FormIntakeService.Receipt receipt;
		Boolean readsSubmissions;

		Test.startTest();
		System.runAs(visitor) {
			readsSubmissions = Schema.SObjectType.Form_Submission__c.isAccessible();
			shown = FormPublicController.getForm(open.Id, null, null);
			hidden = FormPublicController.getForm(internal.Id, null, null);
			FormIntakeService.clockShiftMs = 10000;
			receipt = FormPublicController.submit(shown.ticket, JSON.serialize(donor()), '', null, null, null);
		}
		Test.stopTest();

		Assert.isFalse(readsSubmissions, 'The public set opens no record');
		Assert.isFalse(shown.definition.contains('LastName'), 'The form is shown without its field names');
		Assert.isNull(hidden, 'A form that is not public is not');
		Assert.areEqual(FormIntakeService.RECEIVED, receipt.status, 'The answers are taken');
		System.runAs(admin()) {
			Form_Submission__c stored = [SELECT Form__c, Status__c FROM Form_Submission__c WITH USER_MODE];
			Assert.areEqual(open.Id, stored.Form__c, 'For the form they answered');
			Assert.areEqual(FormIntakeService.RECEIVED, stored.Status__c, 'Waiting for processing');
		}
	}
}

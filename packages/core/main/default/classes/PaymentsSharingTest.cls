/**
 * Payments Staff and Payments Read Only have no View All on payments: they see the payments they own and those shared to them through
 * the Payments Viewers group, and no others. A checkout shares its payment as it is written, and
 * a group made again shares every payment in bulk.
 */
@IsTest(testFor='ApexClass:PaymentsSharing, ApexClass:PaymentsAccessStep, ApexClass:PaymentService')
private class PaymentsSharingTest {
	private static final String STAFF = 'Zzpay Staff';
	private static final String READER = 'Zzpay Reader';

	@TestSetup
	static void createTestUsers() {
		// runs-as: deploying user (creates the test users; no BarnCRM logic runs)
		TestUsers.standardUserWith(STAFF, new List<String>{ 'Payments_Staff' });
		TestUsers.standardUserWith(READER, new List<String>{ 'Payments_Read_Only' });
		TestUsers.fromSetup(STAFF);
		TestUsers.fromSetup(READER);
		PaymentsTestData.admin();
		TestUsers.setupRunner();
	}

	/** A Payments Viewers group of the test's own holding these members; the org's is never written. */
	private static Id testGroup(List<Id> members) {
		Group own = new Group(
			Name = PaymentsSharing.GROUP_LABEL,
			DeveloperName = 'Barn_Test_Payments_' + Math.abs(Crypto.getRandomInteger()),
			Type = 'Regular'
		);
		// A group is a setup object, so it is written in a context of its own (no mixed DML).
		System.runAs(TestUsers.setupRunner()) {
			insert as system own;
			List<GroupMember> rows = new List<GroupMember>();
			for (Id member : members) {
				rows.add(new GroupMember(GroupId = own.Id, UserOrGroupId = member));
			}
			insert as system rows;
		}
		PaymentsSharing.groupName = own.DeveloperName;
		return own.Id;
	}

	private static Set<Id> visibleTo(User person) {
		Set<Id> seen = new Set<Id>();
		System.runAs(person) {
			for (Payment__c row : [SELECT Id FROM Payment__c WITH USER_MODE]) {
				seen.add(row.Id);
			}
		}
		return seen;
	}

	private static Id everyoneId() {
		return [SELECT Id FROM Group WHERE Type = 'Organization' WITH SYSTEM_MODE LIMIT 1].Id;
	}

	private static Integer everyoneMembers(Id groupId) {
		return [
			SELECT COUNT()
			FROM GroupMember
			WHERE GroupId = :groupId AND UserOrGroupId = :everyoneId()
			WITH SYSTEM_MODE
		];
	}

	@IsTest
	static void thePresetDefaultsToEveryoneAndTheGroupKeepsAllInternalUsers() {
		Id groupId = testGroup(new List<Id>{ everyoneId() });
		System.runAs(TestUsers.setupRunner()) {
			Test.startTest();
			new PaymentsAccessStep().afterSync();
			PaymentsSharing.applyPreset(true);
			Test.stopTest();
		}
		Assert.isFalse(PaymentsSharing.chosenOnly(), 'Everyone with Payments access until saved');
		Assert.areEqual(1, everyoneMembers(groupId), 'All Internal Users stay in the group');
	}

	@IsTest
	static void onlyPeopleIChooseTakesAllInternalUsersOutAndTheHourlyCheckNeverPutsThemBack() {
		User staff = TestUsers.fromSetup(STAFF);
		Id groupId = testGroup(new List<Id>{ everyoneId(), staff.Id });

		System.runAs(PaymentsTestData.admin()) {
			Test.startTest();
			Assert.isTrue(PaymentsSharing.savePreset(true), 'Changed');
			Assert.isFalse(PaymentsSharing.savePreset(true), 'Saving it again changes nothing');
			Test.stopTest();
		}
		Assert.isTrue(PaymentsSharing.chosenOnly(), 'Saved org-wide');
		Assert.areEqual(0, everyoneMembers(groupId), 'The queued job takes All Internal Users out');
		Assert.areEqual(
			1,
			[SELECT COUNT() FROM GroupMember WHERE GroupId = :groupId AND UserOrGroupId = :staff.Id WITH SYSTEM_MODE],
			'The people the admin chose stay'
		);

		// The nightly check works in its own transaction and queues nothing while the group is there.
		System.runAs(TestUsers.setupRunner()) {
			new PaymentsAccessStep().afterSync();
		}
		Assert.areEqual(0, everyoneMembers(groupId), 'The nightly check does not add All Internal Users again');
	}

	@IsTest
	static void switchingBackToEveryoneRestoresAllInternalUsers() {
		Id groupId = testGroup(new List<Id>{ everyoneId() });
		// A test runs queued jobs once, at Test.stopTest, so the first change runs its job's work here.
		System.runAs(PaymentsTestData.admin()) {
			PaymentsSharing.savePreset(true);
		}
		System.runAs(TestUsers.setupRunner()) {
			new PaymentsSharing.ApplyJob().execute(null);
		}
		Assert.areEqual(0, everyoneMembers(groupId), 'Out under Only people I choose');

		System.runAs(PaymentsTestData.admin()) {
			Test.startTest();
			PaymentsSharing.savePreset(false);
			Test.stopTest();
		}
		Assert.areEqual(1, everyoneMembers(groupId), 'Back under Everyone with Payments access');
	}

	@IsTest
	static void aGroupMadeAgainUnderOnlyPeopleIChooseHasNoMembers() {
		System.runAs(PaymentsTestData.admin()) {
			PaymentsSharing.savePreset(true);
		}
		String name = 'Barn_Test_Payments_' + Math.abs(Crypto.getRandomInteger());
		PaymentsSharing.groupName = name;
		System.runAs(TestUsers.setupRunner()) {
			Test.startTest();
			new PaymentsAccessStep().afterSync();
			Test.stopTest();
		}
		Id groupId = SetupObjectSelector.groupId(name);
		Assert.isNotNull(groupId, 'The group is made');
		Assert.areEqual(0, [SELECT COUNT() FROM GroupMember WHERE GroupId = :groupId WITH SYSTEM_MODE]);
	}

	@IsTest
	static void anAdminAddsAndRemovesAPersonAndOnlyPeopleAndPublicGroups() {
		User staff = TestUsers.fromSetup(STAFF);
		Id groupId = testGroup(new List<Id>());
		System.runAs(TestUsers.setupRunner()) {
			Assert.isTrue(PaymentsSharing.changeMember(staff.Id, true), 'Added');
			Assert.isFalse(PaymentsSharing.changeMember(staff.Id, true), 'Already a member');
			Assert.isFalse(PaymentsSharing.changeMember(groupId, true), 'Not the group itself');
			Assert.isFalse(PaymentsSharing.changeMember(everyoneId(), true), 'Not All Internal Users');
			Assert.areEqual(1, PaymentsSharing.viewers().size(), 'Listed by name');
			Assert.areEqual('User', PaymentsSharing.viewers()[0].kind);
			Assert.isFalse(PaymentsSharing.search('Zzpay Staff').isEmpty(), 'Found by name');
			Assert.isTrue(PaymentsSharing.search('Z').isEmpty(), 'Two letters at least');
			Assert.isTrue(PaymentsSharing.changeMember(staff.Id, false), 'Removed');
			Assert.isTrue(PaymentsSharing.viewers().isEmpty(), 'Nobody chosen');
		}
	}

	@IsTest
	static void staffSeeTheirOwnAndSharedPaymentsButNoOthers() {
		User staff = TestUsers.fromSetup(STAFF);
		User reader = TestUsers.fromSetup(READER);
		testGroup(new List<Id>{ staff.Id, reader.Id });
		Payment__c owned;
		Payment__c shared;
		Payment__c other;
		System.runAs(PaymentsTestData.admin()) {
			owned = PaymentsTestData.payment(PaymentService.STRIPE, PaymentService.PAID, 10);
			owned.OwnerId = staff.Id;
			update as system owned;
			shared = PaymentsTestData.payment(PaymentService.STRIPE, PaymentService.PAID, 20);
			other = PaymentsTestData.payment(PaymentService.PAYPAL, PaymentService.PAID, 30);

			Test.startTest();
			PaymentsSharing.share(new List<Payment__c>{ shared });
			Test.stopTest();
		}

		Assert.areEqual(
			new Set<Id>{ owned.Id, shared.Id },
			visibleTo(staff),
			'Staff see the payment they own and the one shared to the group, not the other.'
		);
		Assert.areEqual(new Set<Id>{ shared.Id }, visibleTo(reader), 'Read Only sees only what is shared.');
		Assert.isTrue(visibleTo(PaymentsTestData.admin()).contains(other.Id), 'Payments Admin keeps View All.');
	}

	@IsTest
	static void aCheckoutSharesItsPaymentSoStaffCanReadIt() {
		User staff = TestUsers.fromSetup(STAFF);
		Id groupId = testGroup(new List<Id>{ staff.Id });
		Map<String, Object> started;
		System.runAs(PaymentsTestData.admin()) {
			PaymentsTestData.connect(PaymentService.STRIPE);
			PaymentsTestData.processors()
				.answer(
					'checkout/sessions',
					200,
					'{"id":"cs_test_9","url":"https://checkout.stripe.com/c/pay/cs_test_9"}'
				);
			Callable api = (Callable) NamespaceUtil.build('PaymentsApi', Callable.class, 'test');

			Test.startTest();
			started = (Map<String, Object>) api.call(
				'startCheckout',
				new Map<String, Object>{
					'amount' => 25,
					'description' => 'Gala ticket',
					'successUrl' => 'https://example.org/thanks',
					'cancelUrl' => 'https://example.org/sorry',
					'sourceRecordId' => '001000000000001AAA',
					'listener' => 'PaymentServiceTest.Listener'
				}
			);
			Test.stopTest();
		}
		Object read;
		System.runAs(staff) {
			read = ((Callable) NamespaceUtil.build('PaymentsApi', Callable.class, 'test'))
				.call('getPayment', new Map<String, Object>{ 'paymentId' => started.get('paymentId') });
		}

		Id paymentId = (Id) started.get('paymentId');
		Assert.areEqual(
			1,
			[
				SELECT COUNT()
				FROM Payment__Share
				WHERE ParentId = :paymentId AND UserOrGroupId = :groupId
				WITH SYSTEM_MODE
			],
			'Shared with the group as it is written.'
		);
		Assert.isNotNull(read, 'Staff who process a donation page read the payment someone else started.');
	}

	@IsTest
	static void aGroupMadeAgainSharesEveryPaymentInBulk() {
		User staff = TestUsers.fromSetup(STAFF);
		List<Payment__c> payments = new List<Payment__c>();
		System.runAs(PaymentsTestData.admin()) {
			for (Integer i = 0; i < 200; i++) {
				payments.add(
					new Payment__c(
						Processor__c = PaymentService.STRIPE,
						Mode__c = PaymentService.TEST,
						Status__c = PaymentService.PAID,
						Amount__c = 5,
						Currency_Code__c = 'USD',
						Description__c = 'Gala ticket',
						Reference__c = 'bulk' + i
					)
				);
			}
			insert as system payments;
		}
		Assert.isTrue(visibleTo(staff).isEmpty(), 'Without the group, staff see none.');
		String name = 'Barn_Test_Payments_' + Math.abs(Crypto.getRandomInteger());
		PaymentsSharing.groupName = name;

		System.runAs(TestUsers.setupRunner()) {
			Test.startTest();
			new PaymentsAccessStep().afterSync();
			Test.stopTest();
		}

		Id groupId = SetupObjectSelector.groupId(name);
		Id everyone = [SELECT Id FROM Group WHERE Type = 'Organization' WITH SYSTEM_MODE LIMIT 1].Id;
		Assert.isNotNull(groupId, 'The access step makes the missing group.');
		Assert.areEqual(
			1,
			[
				SELECT COUNT()
				FROM GroupMember
				WHERE GroupId = :groupId AND UserOrGroupId = :everyone
				WITH SYSTEM_MODE
			],
			'All Internal Users are its one member.'
		);
		Assert.areEqual(
			200,
			[
				SELECT COUNT()
				FROM Payment__Share
				WHERE UserOrGroupId = :groupId AND RowCause = :Schema.Payment__Share.RowCause.Payments_Viewers__c
				WITH SYSTEM_MODE
			],
			'Every payment is shared, Read Only, in one batch.'
		);
		Assert.areEqual(200, visibleTo(staff).size(), 'Staff now see them through the group.');
	}
}

/**
 * The Pledge Reminders page's Apex: what it shows, and the refusals it reports.
 */
@IsTest(testFor='ApexClass:PledgeReminderController')
private class PledgeReminderControllerTest {
	@TestSetup
	static void setUp() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			GivingTestDataFactory.insertDefaultFund();
		}
	}

	@IsTest
	static void theDefaultPageSaysOffAndListsStepsWithTheirTemplates() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			insert new List<Pledge_Reminder_Step__c>{
				PledgeReminderTestData.buildStep('Week late', 7, 'Email', PledgeReminderTestData.TEMPLATE),
				PledgeReminderTestData.buildStep('Lost', 14, 'Email', 'No_Such_Template'),
				PledgeReminderTestData.buildStep('Letter', 30, 'Letter', null)
			};

			PledgeReminderController.PageView view = PledgeReminderController.getPage();

			Assert.isFalse(view.enabled, 'Reminders are off by default.');
			Assert.areEqual(3, view.steps.size());
			Assert.isTrue(view.steps[0].templateFound);
			Assert.isNotNull(view.steps[0].templateLabel, 'The shipped template is shown by name.');
			Assert.isFalse(view.steps[1].templateFound);
			Assert.isTrue(view.steps[2].templateFound, 'A letter step needs no template.');
			Assert.isFalse(view.scheduled);
			Assert.isTrue(view.reminders.isEmpty());
		}
	}

	@IsTest
	static void sendingWhileOffIsRefusedInWordsAPersonCanRead() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			AcknowledgmentService.sendPermission = true;
			try {
				PledgeReminderController.sendNow();
				Assert.fail('A send while off must be refused.');
			} catch (AuraHandledException refused) {
				Assert.areEqual(BarnHelp.text('Giving', 'Giving_PledgeReminders_Disabled'), refused.getMessage());
			}
		}
	}

	@IsTest
	static void theScheduleToggleStartsAndStopsTheNightlyRun() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Test.startTest();
			Assert.isTrue(PledgeReminderController.setSchedule(true).scheduled);
			Assert.isFalse(PledgeReminderController.setSchedule(false).scheduled);
			Test.stopTest();
		}
	}

	@IsTest
	static void theLetterButtonsReportTheQueueAndTheFile() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			PledgeReminderTestData.enable();
			insert PledgeReminderTestData.buildStep('Final letter', 7, 'Letter', null);
			Contact donor = AcknowledgmentTestData.insertDonor('Ada', 'Byron', 'ada@example.org');
			Commitment__c pledge = PledgeReminderTestData.insertPledge(donor.Id, 7);
			PledgeReminderService.process(
				new List<Scheduled_Payment__c>{
					PledgeReminderTestData.installmentDue(pledge.Id, Date.today().addDays(-7))
				}
			);

			Assert.areEqual(1, PledgeReminderController.getPage().lettersWaiting);
			PledgeReminderController.PageView filed = PledgeReminderController.produceLetters();
			Assert.areEqual(0, filed.lettersWaiting);
			Assert.areEqual(1, filed.lettersAwaitingConfirmation);
			Assert.isNotNull(filed.lettersFileId);
			PledgeReminderController.PageView marked = PledgeReminderController.markLettersSent();
			Assert.areEqual(0, marked.lettersAwaitingConfirmation);
			Assert.areEqual('Sent', marked.reminders[0].status);
		}
	}

	/** Reminders on, without the send permission override `enable` sets. */
	private static void turnOnReminders() {
		ModuleSettings.setForTest('Giving_Pledge_Reminders_Enabled', true);
		insert PledgeReminderTestData.buildStep('Final letter', 7, 'Letter', null);
	}

	@IsTest
	static void staffFileAndConfirmTheLettersForTheirOwnPledge() {
		User staff = TestDataFactory.createUser(
			'ReminderStaff',
			new List<String>{ 'BarnCRM_Staff', 'Fundraising_Staff' }
		);
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			turnOnReminders();
		}
		System.runAs(staff) {
			Contact donor = GivingTestDataFactory.insertHouseholdContact('The Byron Household', 'Ada', 'Byron');
			Commitment__c pledge = PledgeReminderTestData.insertPledge(donor.Id, 7);
			PledgeReminderService.process(
				new List<Scheduled_Payment__c>{
					PledgeReminderTestData.installmentDue(pledge.Id, Date.today().addDays(-7))
				}
			);

			Test.startTest();
			PledgeReminderController.PageView filed = PledgeReminderController.produceLetters();
			PledgeReminderController.PageView marked = PledgeReminderController.markLettersSent();
			Test.stopTest();

			Assert.isTrue(filed.canSend, 'Fundraising Staff may send.');
			Assert.isFalse(filed.canManage, 'The steps and the schedule stay with the administrator.');
			Assert.areEqual(1, filed.lettersAwaitingConfirmation, 'The letter is in a file.');
			Assert.areEqual('Sent', marked.reminders[0].status, 'And marked sent.');
			Assert.areEqual(
				GivingEmailTemplates.options().size(),
				filed.templates.size(),
				'The page lists the email templates staff may use.'
			);
		}
	}

	@IsTest
	static void aReaderCanNeitherSendFileNorSchedule() {
		User reader = TestUsers.standardUserWith(
			'ReminderReader',
			new List<String>{ 'BarnCRM_Read_Only', 'Fundraising_Read_Only' }
		);
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			turnOnReminders();
		}
		PledgeReminderController.PageView page;
		List<String> refusals = new List<String>();

		Test.startTest();
		System.runAs(reader) {
			page = PledgeReminderController.getPage();
			for (String action : new List<String>{ 'send', 'letters', 'mark', 'schedule' }) {
				try {
					switch on action {
						when 'send' {
							PledgeReminderController.sendNow();
						}
						when 'letters' {
							PledgeReminderController.produceLetters();
						}
						when 'mark' {
							PledgeReminderController.markLettersSent();
						}
						when else {
							PledgeReminderController.setSchedule(true);
						}
					}
				} catch (AuraHandledException refused) {
					refusals.add(refused.getMessage());
				}
			}
		}
		Test.stopTest();

		String noPermission = BarnHelp.text('Giving', 'Giving_PledgeReminders_NoPermission');
		Assert.areEqual(1, page.steps.size(), 'A reader sees the steps.');
		Assert.isFalse(page.canSend || page.canManage, 'And is offered no button.');
		Assert.areEqual(
			new List<String>{ noPermission, noPermission, noPermission, noPermission },
			refusals,
			'Every action is refused in plain words.'
		);
		Assert.areEqual(
			0,
			[SELECT COUNT() FROM AsyncApexJob WHERE CreatedById = :reader.Id WITH SYSTEM_MODE],
			'No run or schedule started.'
		);
	}
}

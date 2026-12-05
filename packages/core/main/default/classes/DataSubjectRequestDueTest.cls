/**
 * A data subject request's due date follows its received date: one month on, unless a person
 * set it. The before-save flow Data_Subject_Request_Due does the work and follows the
 * BarnCRM switches (before-save flows), the Governance Hub feature among them;
 * record-triggered flows run in Apex tests.
 */
@IsTest(testFor='ApexTrigger:DataSubjectRequestTrigger')
private class DataSubjectRequestDueTest {
	private static final String ADMIN_SET = 'Corporate_Hub_Admin';

	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith(ADMIN_SET);
	}

	private static Data_Subject_Request__c request(Date received, Date due) {
		return new Data_Subject_Request__c(
			Request_Type__c = 'Access',
			Status__c = 'Received',
			Received_Date__c = received,
			Due_Date__c = due
		);
	}

	/**
	 * Whether the flow runs in this org, the way its Switch decision reads it: custom metadata
	 * is visible to tests and cannot be written by one, so the flow reads the org's own saved
	 * Features Turned On list and Modules Turned Off list. With no saved list, or one naming
	 * Governance Hub, and Governance Hub not turned off as a module, it runs.
	 */
	private static Boolean flowRuns() {
		Setting_Value__mdt features = Setting_Value__mdt.getInstance('Features_Turned_On');
		Setting_Value__mdt modules = Setting_Value__mdt.getInstance('Modules_Turned_Off');
		Boolean featureOff =
			features != null && (features.Value__c == null || !features.Value__c.containsIgnoreCase('GovernanceHub'));
		Boolean moduleOff =
			modules != null &&
			modules.Value__c != null &&
			modules.Value__c.containsIgnoreCase('CorporateHub');
		return !featureOff && !moduleOff;
	}

	/** The due date the flow sets where it runs; blank where Governance Hub is off. */
	private static Date expected(Date due) {
		return flowRuns() ? due : null;
	}

	private static Data_Subject_Request__c reload(Id id) {
		return [
			SELECT Received_Date__c, Due_Date__c
			FROM Data_Subject_Request__c
			WHERE Id = :id
			WITH USER_MODE
		];
	}

	@IsTest
	static void aBlankDueDateIsThirtyDaysAfterReceipt() {
		System.runAs(TestUsers.adminWith(ADMIN_SET)) {
			Date received = Date.today().addDays(-10);
			List<Data_Subject_Request__c> rows = new List<Data_Subject_Request__c>{
				request(received, null),
				request(received.addDays(-5), null)
			};
			insert as user rows;

			Assert.areEqual(expected(received.addDays(30)), reload(rows[0].Id).Due_Date__c, 'First');
			Assert.areEqual(expected(received.addDays(25)), reload(rows[1].Id).Due_Date__c, 'Second, in bulk');
		}
	}

	@IsTest
	static void aDueDateSetByAPersonStays() {
		System.runAs(TestUsers.adminWith(ADMIN_SET)) {
			Date received = Date.today();
			Data_Subject_Request__c row = request(received, received.addDays(90));
			insert as user row;
			Assert.areEqual(received.addDays(90), reload(row.Id).Due_Date__c, 'Extension kept');

			row.Received_Date__c = received.addDays(-3);
			update as user row;
			Assert.areEqual(received.addDays(90), reload(row.Id).Due_Date__c, 'Still kept');
		}
	}

	@IsTest
	static void anUneditedDueDateFollowsAChangedReceivedDate() {
		System.runAs(TestUsers.adminWith(ADMIN_SET)) {
			Date received = Date.today();
			Data_Subject_Request__c row = request(received, null);
			insert as user row;

			row.Received_Date__c = received.addDays(-7);
			update as user row;

			Assert.areEqual(expected(received.addDays(23)), reload(row.Id).Due_Date__c, 'Moved with receipt');
		}
	}

	@IsTest
	static void switchedOffOnTheAutomationPageTheDueDateStaysBlank() {
		System.runAs(TestUsers.adminWith(ADMIN_SET)) {
			insert as system TestDataFactory.automationSetting('Data_Subject_Request_Due', false);
			Data_Subject_Request__c row = request(Date.today(), null);
			insert as user row;

			Assert.isNull(reload(row.Id).Due_Date__c, 'The flow reads its switch and stands down');
		}
	}

	@IsTest
	static void aBypassedUserOrATimedPauseStopsTheFlow() {
		System.runAs(TestUsers.adminWith(ADMIN_SET)) {
			BarnCRM_Automation_Control__c bypass = new BarnCRM_Automation_Control__c(
				SetupOwnerId = UserInfo.getUserId(),
				Bypass__c = true
			);
			insert as system bypass;
			Data_Subject_Request__c bypassed = request(Date.today(), null);
			insert as user bypassed;

			delete as system bypass;
			insert as system new BarnCRM_Automation_Control__c(
				SetupOwnerId = UserInfo.getOrganizationId(),
				Paused_Until__c = System.now().addHours(1)
			);
			Data_Subject_Request__c paused = request(Date.today(), null);
			insert as user paused;

			Assert.isNull(reload(bypassed.Id).Due_Date__c, 'Bypass stops it for this user');
			Assert.isNull(reload(paused.Id).Due_Date__c, 'The timed pause stops it');
		}
	}
}

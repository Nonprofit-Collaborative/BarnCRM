/**
 * Requests and issues: staff log, triage and resolve; the switch refuses new requests;
 * requesters and owners are told; tasks and change requests are made from a request;
 * 200 requests save in one go.
 */
@IsTest(testFor='ApexClass:ProjectRequestHandler, ApexClass:ProjectRequestsController')
private class ProjectRequestsTest {
	@TestSetup
	static void setup() {
		TestUsers.adminWith(ProjectsTestData.ADMIN_SET);
	}

	private static void turnOn() {
		SettingsService.saveValues(
			'Projects_Settings__c',
			new Map<String, Object>{
				'PSA_Enabled__c' => true,
				'Requests_Enabled__c' => true,
				'Change_Requests_Enabled__c' => true
			}
		);
	}

	private static Contact requester() {
		Contact person = TestDataFactory.person(
			new Contact(FirstName = 'Rae', LastName = 'Asker', Email = 'rae@example.org')
		);
		Database.DMLOptions options = new Database.DMLOptions();
		options.DuplicateRuleHeader.allowSave = true;
		Database.insert(person, options, AccessLevel.USER_MODE);
		return person;
	}

	/**
	 * Gives the staff user the requester's organization, so they can see the person, as staff
	 * logging a request for someone can in an org whose accounts are private.
	 */
	private static void shareRequesterWith(Id organizationId, User staff) {
		update as system new Account(Id = organizationId, OwnerId = staff.Id);
	}

	private static Project_Request__c request(String subject, String priority, Id requesterId) {
		return new Project_Request__c(Subject__c = subject, Priority__c = priority, Requester__c = requesterId);
	}

	@IsTest
	static void staffLogTriageAndResolve() {
		User staff = ProjectsTestData.staff('Triager');
		Contact person;
		Id organizationId;
		System.runAs(ProjectsTestData.admin()) {
			turnOn();
			person = requester();
			organizationId = [SELECT AccountId FROM Contact WHERE Id = :person.Id].AccountId;
			shareRequesterWith(organizationId, staff);
		}
		System.runAs(staff) {
			Project_Request__c saved = request('Report totals are wrong', 'High', person.Id);
			insert saved;
			saved = [
				SELECT Due_Date__c, Account__c, Status__c, OwnerId
				FROM Project_Request__c
				WHERE Id = :saved.Id
			];
			Assert.areEqual(
				ProjectRequestHandler.addWeekdays(Date.today(), 2),
				saved.Due_Date__c,
				'High is due in two weekdays'
			);
			Assert.areEqual(organizationId, saved.Account__c, 'Organization from the requester');

			ProjectRequestsController.RequestList mine = ProjectRequestsController.getRequests('mine');
			Assert.isTrue(mine.enabled, 'On');
			Assert.areEqual(1, mine.rows.size(), 'Mine lists it');

			// The panel saves triage and comments through Lightning Data Service as the user;
			// these are the same writes, so the rules and the handler still run.
			try {
				update as user new Project_Request__c(Id = saved.Id, Status__c = 'Resolved');
				Assert.fail('Resolved needs a resolution');
			} catch (DmlException expected) {
				Assert.isNotNull(expected.getDmlMessage(0), 'Refused in words');
			}
			insert as user new Project_Request_Comment__c(
				Request__c = saved.Id,
				Body__c = 'Looking into it',
				Shared__c = true
			);
			insert as user new Project_Request_Comment__c(
				Request__c = saved.Id,
				Body__c = 'Staff note',
				Shared__c = false
			);
			update as user new Project_Request__c(
				Id = saved.Id,
				Status__c = 'Resolved',
				Resolution__c = 'Fixed the filter',
				Due_Date__c = Date.today()
			);
			ProjectRequestsController.Detail detail = ProjectRequestsController.getRequest(saved.Id);
			Assert.areEqual('Resolved', detail.status, 'Resolved');
			Assert.areEqual(2, detail.comments.size(), 'Both comments');
			Assert.isNotNull(
				[SELECT Resolved_Date__c FROM Project_Request__c WHERE Id = :saved.Id].Resolved_Date__c,
				'Resolved Date stamped'
			);
			Assert.areEqual(
				2,
				ProjectRequestHandler.sent.size(),
				'Requester emailed the shared comment and the resolution, not the staff note'
			);
			Assert.areEqual(1, ProjectRequestsController.getRequests('closed').rows.size(), 'Closed view');
		}
	}

	@IsTest
	static void theSwitchRefusesNewRequests() {
		System.runAs(ProjectsTestData.admin()) {
			Database.SaveResult off = Database.insert(request('Off', 'Low', null), false);
			Assert.isFalse(off.isSuccess(), 'Refused while requests are off');
			Assert.areEqual(
				BarnHelp.text('Projects', 'Projects_Requests_TurnedOff'),
				off.getErrors()[0].getMessage(),
				'By the request rules, saying how to turn them on'
			);
			Assert.isFalse(ProjectRequestsController.getRequests('open').enabled, 'Page off');
			turnOn();
			Assert.isTrue(Database.insert(request('Inside', 'Low', null), false).isSuccess(), 'Staff request saved');
		}
	}

	@IsTest
	static void aReadOnlyUserSeesTheRequestsAndCannotAddOne() {
		System.runAs(ProjectsTestData.admin()) {
			turnOn();
			insert request('Seen by everyone', 'Low', null);
		}
		User reader = TestUsers.standardUserWith('Reader', new List<String>{ 'Projects_Read_Only' });
		System.runAs(reader) {
			Assert.areEqual(1, ProjectRequestsController.getRequests('open').rows.size(), 'Read access lists it');
			Assert.isFalse(
				Database.insert(request('Not allowed', 'Low', null), false, AccessLevel.USER_MODE).isSuccess(),
				'Read Only cannot add'
			);
		}
	}

	@IsTest
	static void tasksAndChangeRequestsComeFromARequest() {
		System.runAs(ProjectsTestData.admin()) {
			turnOn();
			Project_Request__c saved = request('Build an intake form', 'Low', null);
			saved.Description__c = 'For the spring program';
			insert saved;
			try {
				ProjectRequestsController.createTask(saved.Id);
				Assert.fail('Needs a project');
			} catch (AuraHandledException expected) {
				Assert.isNotNull(expected.getMessage(), 'Refused in words');
			}
			Project__c project = ProjectsTestData.project('Active', 10);
			update as user new Project_Request__c(Id = saved.Id, Project__c = project.Id);
			Id taskId = ProjectRequestsController.createTask(saved.Id);
			Id changeId = ProjectRequestsController.createChangeRequest(saved.Id);
			ProjectRequestsController.Detail detail = ProjectRequestsController.getRequest(saved.Id);
			Assert.areEqual(taskId, detail.taskId, 'Task linked');
			Assert.areEqual(changeId, detail.changeRequestId, 'Change request linked');
			Assert.areEqual('In Progress', detail.status, 'New moves to In Progress');
			Assert.areEqual(
				'Draft',
				[SELECT Status__c FROM Project_Change_Request__c WHERE Id = :changeId].Status__c,
				'Draft change request'
			);
		}
	}

	@IsTest
	static void twoHundredRequestsSaveTogether() {
		User owner = ProjectsTestData.staff('Bulk');
		System.runAs(ProjectsTestData.admin()) {
			turnOn();
			List<Project_Request__c> rows = new List<Project_Request__c>();
			for (Integer i = 0; i < 200; i++) {
				Project_Request__c row = request('Bulk ' + i, 'Urgent', null);
				row.OwnerId = owner.Id;
				rows.add(row);
			}
			Test.startTest();
			insert rows;
			Test.stopTest();
			Assert.areEqual(
				200,
				[SELECT COUNT() FROM Project_Request__c WHERE Due_Date__c != NULL],
				'Every request has a due date'
			);
			Assert.areEqual(50, ProjectRequestHandler.sent.size(), 'Notices capped at 50');
			Assert.areEqual(0, ProjectRequestsController.getRequests('overdue').rows.size(), 'None overdue yet');
		}
	}

	@IsTest
	static void weekdaysSkipTheWeekend() {
		// runs-as: deploying user (pure logic: date arithmetic, no DML or SOQL)
		Date friday = Date.newInstance(2026, 11, 13);
		Assert.areEqual(Date.newInstance(2026, 11, 16), ProjectRequestHandler.addWeekdays(friday, 1), 'Monday');
		Assert.areEqual(Date.newInstance(2026, 11, 20), ProjectRequestHandler.addWeekdays(friday, 5), 'Next Friday');
	}
}

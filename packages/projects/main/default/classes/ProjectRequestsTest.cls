/**
 * Requests and issues: staff log, triage and resolve; the switches refuse new and
 * outside requests; a portal save (a user with no request access, saving in system mode as the
 * portal does) keeps the sent fields, lands in the Requests queue and turns a reply into a shared
 * comment; requesters and owners are told; tasks and change requests are made from a request;
 * 200 requests save in one go.
 */
@IsTest(testFor='ApexClass:ProjectRequestHandler, ApexClass:ProjectRequestsController')
private class ProjectRequestsTest {
	@TestSetup
	static void setup() {
		TestUsers.adminWith(ProjectsTestData.ADMIN_SET);
	}

	private static void turnOn(Boolean external) {
		SettingsService.saveValues(
			'Projects_Settings__c',
			new Map<String, Object>{
				'Requests_Enabled__c' => true,
				'Requests_External_Enabled__c' => external,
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
	 * Saves as Portal Builder's `PortalData` does: without sharing, in system mode. Its
	 * integration user cannot see the requester, which an org with private accounts would
	 * otherwise refuse on the Requester lookup.
	 */
	private without sharing class PortalSave {
		void insertRequest(Project_Request__c row) {
			Database.insert(row, AccessLevel.SYSTEM_MODE);
		}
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
			turnOn(false);
			person = requester();
			organizationId = [SELECT AccountId FROM Contact WHERE Id = :person.Id].AccountId;
			shareRequesterWith(organizationId, staff);
		}
		System.runAs(staff) {
			Project_Request__c saved = request('Report totals are wrong', 'High', person.Id);
			insert saved;
			saved = [
				SELECT Channel__c, Due_Date__c, Account__c, Status__c, OwnerId
				FROM Project_Request__c
				WHERE Id = :saved.Id
			];
			Assert.areEqual('Staff', saved.Channel__c, 'Staff channel');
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
	static void switchesRefuseNewAndOutsideRequests() {
		System.runAs(ProjectsTestData.admin()) {
			Database.SaveResult off = Database.insert(request('Off', 'Low', null), false);
			Assert.isFalse(off.isSuccess(), 'Refused while requests are off');
			Assert.areEqual(
				BarnHelp.text('Projects', 'Projects_Requests_TurnedOff'),
				off.getErrors()[0].getMessage(),
				'By the request rules, saying how to turn them on'
			);
			Assert.isFalse(ProjectRequestsController.getRequests('open').enabled, 'Page off');
			turnOn(false);
			Project_Request__c outside = request('Outside', 'Low', null);
			outside.Channel__c = ProjectRequestHandler.PARTNER;
			Assert.isFalse(Database.insert(outside, false).isSuccess(), 'Outside refused while external is off');
			Assert.isTrue(Database.insert(request('Inside', 'Low', null), false).isSuccess(), 'Staff request saved');
		}
	}

	@IsTest
	static void aPortalSaveKeepsSentFieldsAndRepliesBecomeComments() {
		ProjectsTestData.createRequestsQueue();
		User portal = TestUsers.standardUser('PortalApi');
		User owner = ProjectsTestData.staff('Owner');
		Contact person;
		System.runAs(ProjectsTestData.admin()) {
			turnOn(true);
			person = requester();
		}
		Project_Request__c incoming = request('Please add a user', 'Medium', person.Id);
		System.runAs(portal) {
			new PortalSave().insertRequest(incoming);
		}
		// The team works the Requests queue as its members (admin guide, Assigning): an
		// administrator adds them in Setup.
		System.runAs(TestUsers.setupRunner()) {
			insert as system new GroupMember(
				GroupId = ProjectsTestData.requestsQueueId(),
				UserOrGroupId = ProjectsTestData.admin().Id
			);
		}
		System.runAs(ProjectsTestData.admin()) {
			Project_Request__c saved = [
				SELECT Channel__c, OwnerId
				FROM Project_Request__c
				WHERE Id = :incoming.Id
			];
			Assert.areEqual('Portal', saved.Channel__c, 'Portal channel');
			Assert.areEqual(ProjectsTestData.requestsQueueId(), saved.OwnerId, 'Lands in the Requests queue');
			update new Project_Request__c(Id = incoming.Id, OwnerId = owner.Id, Status__c = 'Waiting on Requester');
			Assert.isTrue(ProjectRequestHandler.sent.size() >= 1, 'The new owner is told');
		}
		System.runAs(portal) {
			Database.update(
				new Project_Request__c(Id = incoming.Id, Priority__c = 'Urgent', Reply__c = 'It is for Sam'),
				AccessLevel.SYSTEM_MODE
			);
		}
		System.runAs(ProjectsTestData.admin()) {
			Project_Request__c after = [
				SELECT Priority__c, Status__c, Reply__c, (SELECT Body__c, Shared__c, From_Requester__c FROM Comments__r)
				FROM Project_Request__c
				WHERE Id = :incoming.Id
			];
			Assert.areEqual('Medium', after.Priority__c, 'The requester cannot re-prioritize');
			Assert.areEqual('In Progress', after.Status__c, 'A reply reopens');
			Assert.isNull(after.Reply__c, 'Reply cleared');
			Assert.areEqual(1, after.Comments__r.size(), 'One comment');
			Assert.isTrue(after.Comments__r[0].From_Requester__c, 'From the requester');
			Assert.isTrue(after.Comments__r[0].Shared__c, 'Shared');
		}
	}

	@IsTest
	static void tasksAndChangeRequestsComeFromARequest() {
		System.runAs(ProjectsTestData.admin()) {
			turnOn(false);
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

	/**
	 * QA review Q4: replies are taken off the rows before update and kept in a static map until
	 * after update writes them as comments. 205 rows run in two chunks, and every reply becomes
	 * a comment only while each chunk adds to the map rather than replacing it.
	 */
	@IsTest
	static void repliesOnMoreThanTwoHundredRequestsAllBecomeComments() {
		System.runAs(ProjectsTestData.admin()) {
			turnOn(false);
			List<Project_Request__c> rows = new List<Project_Request__c>();
			for (Integer i = 0; i < 205; i++) {
				rows.add(request('Bulk reply ' + i, 'Low', null));
			}
			insert rows;
			List<Project_Request__c> replies = new List<Project_Request__c>();
			for (Project_Request__c row : rows) {
				replies.add(new Project_Request__c(Id = row.Id, Reply__c = 'Looking at it'));
			}

			Test.startTest();
			// In system mode, as the portal writes a requester's reply: no role edits Reply.
			update as system replies;
			Test.stopTest();

			Assert.areEqual(
				205,
				[SELECT COUNT() FROM Project_Request_Comment__c WHERE Request__c IN :rows],
				'One comment per reply, in both chunks'
			);
			// Reply__c is long text, which SOQL cannot filter on, so it is checked row by row.
			for (Project_Request__c row : [
				SELECT Reply__c
				FROM Project_Request__c
				WHERE Id IN :rows
			]) {
				Assert.isNull(row.Reply__c, 'Every reply is cleared');
			}
		}
	}

	@IsTest
	static void twoHundredRequestsSaveTogether() {
		User owner = ProjectsTestData.staff('Bulk');
		System.runAs(ProjectsTestData.admin()) {
			turnOn(false);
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

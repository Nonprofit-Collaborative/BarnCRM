/**
 * Projects Home and the project board return what they draw; Log Time, Draft Status Update, utilization and the billable export
 * do what the guides say; and a refusal reaches the screen in words.
 */
@IsTest(testFor='ApexClass:ProjectsController, ApexClass:ProjectReporting, ApexClass:Projects')
private class ProjectsControllerTest {
	@TestSetup
	static void setup() {
		TestUsers.adminWith(ProjectsTestData.ADMIN_SET);
	}

	@IsTest
	static void theBoardAndHomeReturnWhatTheyDraw() {
		System.runAs(ProjectsTestData.admin()) {
			Project__c project = ProjectsTestData.project('Active', null);
			Project_Phase__c phase = new Project_Phase__c(Project__c = project.Id, Name = 'Build', Sort_Order__c = 10);
			insert phase;
			Project_Task__c task = ProjectsTestData.task(project.Id, 'Configure', Date.today().addDays(3), false);

			// Add Task and the status menu write through Lightning Data Service;
			// these are the records they write.
			Project_Task__c added = new Project_Task__c(
				Project__c = project.Id,
				Phase__c = phase.Id,
				Name = 'Go-Live',
				Status__c = 'Not Started',
				Due_Date__c = Date.today().addDays(5),
				Milestone__c = true
			);
			insert as user added;
			update as user new Project_Task__c(Id = task.Id, Status__c = 'Done', Completed_Date__c = Date.today());

			Test.startTest();
			ProjectsController.Board board = ProjectsController.getBoard(project.Id);
			ProjectsController.Home home = ProjectsController.getHome();
			Test.stopTest();

			Assert.areEqual(1, board.phases.size(), 'The phase');
			Assert.areEqual(2, board.tasks.size(), 'Both tasks');
			Assert.areEqual(1, board.project.tasksDone, 'One done');
			Assert.isTrue(board.timeTracking, 'Time tracking ships on');
			Assert.isTrue(board.canCreateTime, 'An admin may log time');
			Assert.isTrue(board.canCreateExpense, 'An admin may add an expense');
			Assert.isTrue(home.canManage, 'Admin manages');
			Assert.areEqual(2, home.templates.size(), 'The two shipped templates');
			Assert.areEqual(0, home.myTasks.size(), 'Assigned task is done; the added one has no owner');
			Assert.isFalse(home.firstRun, 'A project exists, so there is no first-run panel.');
		}
	}

	@IsTest
	static void theFiguresCountActiveProjectsAndThisMonthsHours() {
		System.runAs(ProjectsTestData.admin()) {
			Project__c project = ProjectsTestData.project('Active', null);
			ProjectsTestData.project('On Hold', null);
			ProjectsTestData.time(project.Id, 6, true);
			ProjectsTestData.time(project.Id, 1.5, false);

			Test.startTest();
			Map<String, Decimal> figures = ProjectsController.getHome().figures;
			Test.stopTest();

			Assert.areEqual(1, figures.get('active'), 'Only the active project');
			Assert.areEqual(7.5, figures.get('hours'), 'Hours logged this month, with time tracking on');
			Assert.isFalse(figures.containsKey('requests'), 'Requests are off, so no open requests figure');
		}
	}

	@IsTest
	static void theFirstRunPanelShowsBeforeTheFirstProject() {
		System.runAs(ProjectsTestData.admin()) {
			Test.startTest();
			ProjectsController.Home home = ProjectsController.getHome();
			Test.stopTest();
			Assert.isTrue(home.firstRun, 'No project exists yet, and an admin may create one.');
		}
	}

	@IsTest
	static void logTimeAndDraftStatusUpdate() {
		System.runAs(ProjectsTestData.admin()) {
			Project__c project = ProjectsTestData.project('Active', 10);
			Project_Task__c finished = ProjectsTestData.task(project.Id, 'Interviews', Date.today(), false);
			ProjectsTestData.task(project.Id, 'Design sign-off', Date.today().addDays(7), true);
			Project_Task__c blocked = ProjectsTestData.task(
				project.Id,
				'Data cleanup',
				Date.today().addDays(-10),
				false
			);
			update new Project_Task__c(Id = blocked.Id, Status__c = 'Blocked');
			update as user new Project_Task__c(Id = finished.Id, Status__c = 'Done', Completed_Date__c = Date.today());

			Test.startTest();
			ProjectsController.logTime(project.Id, finished.Id, null, 4, true, 'Interviews');
			ProjectsController.refreshHealth(project.Id);
			Id updateId = ProjectsController.draftStatusUpdate(project.Id);
			Test.stopTest();

			Project_Status_Update__c draft = [
				SELECT
					Health__c,
					Percent_Complete__c,
					Actual_Hours__c,
					Summary__c,
					Accomplishments__c,
					Next_Steps__c,
					Risks__c
				FROM Project_Status_Update__c
				WHERE Id = :updateId
				WITH SYSTEM_MODE
			];
			Assert.areEqual('At Risk', draft.Health__c, 'The blocked task is ten days late');
			Assert.areEqual(33, draft.Percent_Complete__c, 'One of three tasks');
			Assert.areEqual(4, draft.Actual_Hours__c, 'The logged hours');
			Assert.isTrue(draft.Accomplishments__c.contains('Interviews'), 'Done since the start');
			Assert.isTrue(draft.Next_Steps__c.contains('Design sign-off'), 'Due in the next 14 days');
			Assert.isTrue(draft.Risks__c.contains('Data cleanup'), 'Blocked and late');
			Assert.isNotNull(draft.Summary__c, 'A summary line');
		}
	}

	@IsTest
	static void utilizationAndTheBillableExport() {
		System.runAs(ProjectsTestData.admin()) {
			Project__c project = ProjectsTestData.project('Active', null);
			ProjectsTestData.time(project.Id, 6, true);
			ProjectsTestData.time(project.Id, 2, false);
			Date monday = Date.today().toStartOfWeek();
			insert new Project_Assignment__c(
				Project__c = project.Id,
				Resource__c = UserInfo.getUserId(),
				Planned_Hours__c = 28,
				Start_Date__c = monday,
				End_Date__c = monday.addDays(13)
			);

			Test.startTest();
			List<ProjectReporting.Utilization> people = ProjectsController.getUtilization(monday, monday.addDays(6));
			List<Map<String, Object>> first = ProjectsController.exportBillable(Date.today(), Date.today(), false);
			List<Map<String, Object>> second = ProjectsController.exportBillable(Date.today(), Date.today(), false);
			List<Map<String, Object>> again = ProjectsController.exportBillable(Date.today(), Date.today(), true);
			Test.stopTest();

			Assert.areEqual(1, people.size(), 'One person');
			Assert.areEqual(8, people[0].logged, 'All hours');
			Assert.areEqual(6, people[0].billable, 'Billable hours');
			Assert.areEqual(14, people[0].planned, 'Half the assignment falls in the week');
			Assert.areEqual(40, people[0].capacity, 'One week of capacity');
			Assert.areEqual(1, first.size(), 'Only the billable entry');
			Assert.areEqual(600, first[0].get('amount'), 'Hours times the project rate');
			Assert.areEqual(0, second.size(), 'Exported entries are skipped');
			Assert.areEqual(1, again.size(), 'Unless asked for');
		}
	}

	@IsTest
	static void aRefusalIsShownInWords() {
		User staff = ProjectsTestData.staff('Staff');
		Project__c project;
		System.runAs(ProjectsTestData.admin()) {
			project = ProjectsTestData.project('Active', null);
		}
		System.runAs(staff) {
			try {
				ProjectsController.exportBillable(Date.today(), Date.today(), false);
				Assert.fail('Staff cannot export');
			} catch (AuraHandledException expected) {
				Assert.areEqual(
					BarnHelp.text('Projects', 'Projects_Error_NoPermission'),
					expected.getMessage(),
					'In words'
				);
			}
			try {
				ProjectsController.getUtilization(Date.today(), Date.today().addDays(-1));
				Assert.fail('A backwards range is refused');
			} catch (AuraHandledException expected) {
				Assert.areEqual(BarnHelp.text('Projects', 'Projects_Range_Invalid'), expected.getMessage(), 'In words');
			}
			try {
				ProjectsController.logTime(project.Id, null, Date.today(), 0, false, null);
				Assert.fail('Zero hours are refused');
			} catch (AuraHandledException expected) {
				Assert.isTrue(expected.getMessage().contains('24'), 'The validation rule message');
			}
		}
	}

	@IsTest
	static void staffLogTimeAndAReaderOnlySeesTheBoard() {
		Project__c project;
		System.runAs(ProjectsTestData.admin()) {
			project = ProjectsTestData.project('Active', null);
		}
		User staff = TestUsers.standardUserWith('BoardStaff', new List<String>{ 'BarnCRM_Staff', 'Projects_Staff' });
		User reader = TestUsers.standardUserWith(
			'BoardReader',
			new List<String>{ 'BarnCRM_Read_Only', 'Projects_Read_Only' }
		);
		ProjectsController.Board forStaff;
		ProjectsController.Board forReader;
		String noTime;
		String noUpdate;

		Test.startTest();
		System.runAs(staff) {
			ProjectsController.logTime(project.Id, null, Date.today(), 2, true, 'Setup');
			ProjectsController.draftStatusUpdate(project.Id);
			forStaff = ProjectsController.getBoard(project.Id);
		}
		System.runAs(reader) {
			forReader = ProjectsController.getBoard(project.Id);
			try {
				ProjectsController.logTime(project.Id, null, Date.today(), 5, true, 'Not mine');
			} catch (AuraHandledException refused) {
				noTime = refused.getMessage();
			}
			try {
				ProjectsController.draftStatusUpdate(project.Id);
			} catch (AuraHandledException refused) {
				noUpdate = refused.getMessage();
			}
		}
		Test.stopTest();

		Assert.isTrue(forStaff.canCreateTime && forStaff.canCreateExpense, 'Projects Staff is enough');
		Assert.isFalse(forReader.canCreateTime || forReader.canCreateExpense, 'A reader is offered no button');
		Assert.isTrue(String.isNotBlank(noTime), 'Logging time is refused in words');
		Assert.isTrue(String.isNotBlank(noUpdate), 'And so is a status update');
		System.runAs(ProjectsTestData.admin()) {
			List<Time_Entry__c> entries = [SELECT User__c, Hours__c FROM Time_Entry__c];
			Assert.areEqual(1, entries.size(), 'Only the staff time is stored');
			Assert.areEqual(staff.Id, entries[0].User__c, 'In their own name');
			Assert.areEqual(1, [SELECT COUNT() FROM Project_Status_Update__c], 'With one status update');
		}
	}
}

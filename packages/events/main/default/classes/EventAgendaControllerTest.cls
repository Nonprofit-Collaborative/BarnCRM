/**
 * Dana builds the community conference's agenda: Admin and Developer tracks, a keynote in no
 * track, and a talk she moves from one track to another.
 */
@IsTest(testFor='ApexClass:EventAgendaController')
private class EventAgendaControllerTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith('Events_Admin');
	}

	private static User staff() {
		return TestUsers.adminWith('Events_Admin');
	}

	private static Event__c conference(Datetime start) {
		Event__c record = new Event__c(
			Name = 'Community Dreamin',
			Status__c = 'Open',
			Format__c = 'In Person',
			Start__c = start,
			End__c = start.addHours(8)
		);
		insert as user record;
		return record;
	}

	private static Event_Session__c session(Event__c event, String name, Datetime start) {
		return new Event_Session__c(
			Event__c = event.Id,
			Name = name,
			Start__c = start,
			End__c = start == null ? null : start.addHours(1),
			Room__c = 'Hall A'
		);
	}

	@IsTest
	static void listsTracksInOrderAndSessionsByTime() {
		System.runAs(staff()) {
			Datetime start = Datetime.now().addDays(30);
			Event__c event = conference(start);
			Event_Track__c developers = new Event_Track__c(Event__c = event.Id, Name = 'Developers', Sort_Order__c = 2);
			Event_Track__c admins = new Event_Track__c(Event__c = event.Id, Name = 'Admins', Sort_Order__c = 1);
			insert as user new List<Event_Track__c>{ developers, admins };
			Event_Session__c talk = session(event, 'Flows 101', start.addHours(2));
			talk.Track__c = admins.Id;
			insert as user new List<Event_Session__c>{
				talk,
				session(event, 'Keynote', start),
				session(event, 'Lightning Talks', null)
			};

			Test.startTest();
			EventAgendaController.Agenda agenda = EventAgendaController.getAgenda(event.Id);
			Test.stopTest();

			Assert.areEqual('Admins', agenda.tracks[0].name, 'By sort order');
			Assert.areEqual(3, agenda.sessions.size(), 'Every session');
			Assert.areEqual('Keynote', agenda.sessions[0].name, 'By start time');
			Assert.areEqual(admins.Id, agenda.sessions[1].trackId, 'With its track');
			Assert.isNull(agenda.sessions[2].startsAt, 'Unscheduled last');
			Assert.isTrue(agenda.canMove && agenda.canAddSession, 'Staff may build it');
		}
	}

	@IsTest
	static void sessionsCarryTheirSpeakersForTheClashCheck() {
		System.runAs(staff()) {
			Datetime start = Datetime.now().addDays(30);
			Event__c event = conference(start);
			Contact person = TestDataFactory.person(new Contact(FirstName = 'Ana', LastName = 'Garcia'));
			insert as user person;
			Event_Speaker__c speaker = new Event_Speaker__c(Event__c = event.Id, Contact__c = person.Id);
			insert as user speaker;
			Event_Session__c talk = session(event, 'Flows 101', start.addHours(1));
			insert as user talk;
			insert as user new Session_Speaker__c(
				Event_Session__c = talk.Id,
				Event_Speaker__c = speaker.Id,
				Role__c = 'Speaker'
			);

			Test.startTest();
			EventAgendaController.Agenda agenda = EventAgendaController.getAgenda(event.Id);
			Test.stopTest();

			Assert.areEqual(
				new List<String>{ speaker.Id },
				agenda.sessions[0].speakerIds,
				'The session names its speaker'
			);
		}
	}

	@IsTest
	static void refusesAnotherEventsTrackAndTimesOutsideTheEvent() {
		System.runAs(staff()) {
			Datetime start = Datetime.now().addDays(30);
			Event__c event = conference(start);
			Event__c other = conference(start.addDays(60));
			Event_Track__c foreign = new Event_Track__c(Event__c = other.Id, Name = 'Elsewhere');
			insert as user foreign;
			Event_Session__c talk = session(event, 'Flows 101', start.addHours(1));
			insert as user talk;
			Event_Session__c late = session(event, 'After Hours', start.addHours(9));
			Event_Session__c half = session(event, 'Half', start.addHours(1));
			half.End__c = null;

			Test.startTest();
			Boolean refused = false;
			try {
				// The Agenda tab moves a session through Lightning Data Service.
				update as user new Event_Session__c(Id = talk.Id, Track__c = foreign.Id);
			} catch (DmlException e) {
				refused = true;
			}
			List<Database.SaveResult> results = Database.insert(
				new List<Event_Session__c>{ late, half },
				false,
				AccessLevel.USER_MODE
			);
			Test.stopTest();

			Assert.isTrue(refused, 'A track of another event is refused');
			Assert.isFalse(results[0].isSuccess(), 'A session falls inside the event');
			Assert.isFalse(results[1].isSuccess(), 'A session has a start and an end, or neither');
		}
	}

	@IsTest
	static void deletingATrackKeepsItsSessions() {
		System.runAs(staff()) {
			Datetime start = Datetime.now().addDays(30);
			Event__c event = conference(start);
			Event_Track__c admins = new Event_Track__c(Event__c = event.Id, Name = 'Admins');
			insert as user admins;
			Event_Session__c talk = session(event, 'Flows 101', start.addHours(1));
			talk.Track__c = admins.Id;
			insert as user talk;

			Test.startTest();
			delete as user admins;
			Test.stopTest();

			Event_Session__c saved = [
				SELECT Track__c
				FROM Event_Session__c
				WHERE Id = :talk.Id
				WITH USER_MODE
			];
			Assert.isNull(saved.Track__c, 'The session stays, with no track');
		}
	}

	@IsTest
	static void staffMayBuildTheAgendaAReaderOnlySeesIt() {
		Event__c event;
		System.runAs(staff()) {
			event = conference(Datetime.now().addDays(30));
			insert as user session(event, 'Keynote', event.Start__c);
		}
		User builder = TestUsers.standardUserWith('AgendaStaff', new List<String>{ 'BarnCRM_Staff', 'Events_Staff' });
		User reader = TestUsers.standardUserWith(
			'AgendaReader',
			new List<String>{ 'BarnCRM_Read_Only', 'Events_Read_Only' }
		);
		EventAgendaController.Agenda forStaff;
		EventAgendaController.Agenda forReader;

		Test.startTest();
		System.runAs(builder) {
			forStaff = EventAgendaController.getAgenda(event.Id);
		}
		System.runAs(reader) {
			forReader = EventAgendaController.getAgenda(event.Id);
		}
		Test.stopTest();

		Assert.areEqual(1, forStaff.sessions.size(), 'Staff see the session');
		Assert.isTrue(forStaff.canMove && forStaff.canAddSession && forStaff.canAddTrack, 'And may build with it');
		Assert.areEqual(1, forReader.sessions.size(), 'A reader sees it too');
		Assert.isFalse(forReader.canMove || forReader.canAddSession || forReader.canAddTrack, 'And changes nothing');
	}

	@IsTest
	static void someoneWithoutEventsIsShownNoAgenda() {
		Event__c event;
		System.runAs(staff()) {
			event = conference(Datetime.now().addDays(30));
		}
		System.runAs(TestUsers.standardUserWith('AgendaOutsider', new List<String>{ 'BarnCRM_Read_Only' })) {
			String message;
			try {
				EventAgendaController.getAgenda(event.Id);
			} catch (AuraHandledException refused) {
				message = refused.getMessage();
			}
			Assert.areEqual(BarnHelp.text('Events', 'Events_Agenda_LoadFailed'), message, 'Refused in plain words');
		}
	}
}

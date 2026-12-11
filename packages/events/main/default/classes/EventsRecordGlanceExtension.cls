/**
 * Events at a Glance: the card Events adds to Core's Contact and Account record pages through
 * the record glance seam.
 *
 * For a person: the next event they are registered for and how many events they attended this
 * year. For an account: how many events its people (contacts whose Primary Affiliation is the
 * account) attended this year, and how many of this year's events it sponsors (not declined).
 * Everything is read from the attendee and sponsor records with the viewer's own access, so it
 * is what a report on them shows. A viewer who cannot read them, and a record with nothing to
 * show, gets no card.
 */
@NamespaceAccessible
public with sharing class EventsRecordGlanceExtension implements RecordGlanceExtension {
	private static final String ATTENDED = 'Attended';
	private static final String REGISTERED = 'Registered';
	private static final String DECLINED = 'Declined';

	@NamespaceAccessible
	public EventsRecordGlanceExtension() {
		// Built by name from Core (RecordGlanceExtensions), so it needs a public constructor.
	}

	public RecordGlance.Card glance(Id recordId) {
		if (recordId == null || !Schema.SObjectType.Event_Attendee__c.isAccessible()) {
			return null;
		}
		Schema.SObjectType objectType = recordId.getSObjectType();
		try {
			if (objectType == Contact.SObjectType) {
				return personCard(recordId);
			}
			if (objectType == Account.SObjectType) {
				return accountCard(recordId);
			}
		} catch (QueryException noAccess) {
			// The viewer cannot read the event fields: no card, rather than an error.
			return null;
		}
		return null;
	}

	private static RecordGlance.Card personCard(Id contactId) {
		Integer attended = [
			SELECT COUNT()
			FROM Event_Attendee__c
			WHERE
				Contact__c = :contactId
				AND Status__c = :ATTENDED
				AND Event_Registration__r.Event__r.Start__c = THIS_YEAR
			WITH USER_MODE
		];
		List<Event_Attendee__c> next = [
			SELECT Event_Registration__r.Event__r.Name, Event_Registration__r.Event__r.Start__c
			FROM Event_Attendee__c
			WHERE
				Contact__c = :contactId
				AND Status__c = :REGISTERED
				AND Event_Registration__r.Event__r.Start__c >= :Datetime.now()
			WITH USER_MODE
			ORDER BY Event_Registration__r.Event__r.Start__c ASC
			LIMIT 1
		];
		if (attended == 0 && next.isEmpty()) {
			return null;
		}
		Event__c nextEvent = next.isEmpty() ? null : next[0].Event_Registration__r.Event__r;
		return newCard()
			.addText(BarnHelp.text('Events', 'Events_Glance_NextEvent'), nextEvent?.Name)
			.addDate(BarnHelp.text('Events', 'Events_Glance_NextDate'), nextEvent?.Start__c?.date())
			.addNumber(BarnHelp.text('Events', 'Events_Glance_Attended'), attended);
	}

	private static RecordGlance.Card accountCard(Id accountId) {
		Integer attended = [
			SELECT COUNT()
			FROM Event_Attendee__c
			WHERE
				Contact__r.Primary_Affiliation__c = :accountId
				AND Status__c = :ATTENDED
				AND Event_Registration__r.Event__r.Start__c = THIS_YEAR
			WITH USER_MODE
		];
		Integer sponsored = 0;
		if (Schema.SObjectType.Event_Sponsor__c.isAccessible()) {
			sponsored = [
				SELECT COUNT()
				FROM Event_Sponsor__c
				WHERE Account__c = :accountId AND Status__c != :DECLINED AND Event__r.Start__c = THIS_YEAR
				WITH USER_MODE
			];
		}
		if (attended == 0 && sponsored == 0) {
			return null;
		}
		return newCard()
			.addNumber(BarnHelp.text('Events', 'Events_Glance_PeopleAttended'), attended)
			.addNumber(BarnHelp.text('Events', 'Events_Glance_Sponsored'), sponsored);
	}

	private static RecordGlance.Card newCard() {
		return new RecordGlance.Card('events', BarnHelp.text('Events', 'Events_Glance_Title'), 'custom:custom89');
	}
}

/**
 * The portal action `Events.SendPaymentLink`, and the attendee app's actions through
 * `EventAttendeeApp`. Core finds this class by name
 * (the module catalog's `Extensions__c`); Portal Builder has already checked the record is
 * on the person's page.
 *
 * `without sharing` and system mode: the portal's integration user has no object
 * access. Reads and writes name only the verified person's own records.
 *
 * `@NamespaceAccessible` with a public no-argument constructor because Core resolves it by name.
 */
@NamespaceAccessible
public without sharing class EventsPortalExtension implements PortalActionExtension {
	/** Emails the person their own registration's current payment link again. */
	public static final String SEND_LINK = 'Events.SendPaymentLink';

	@NamespaceAccessible
	public EventsPortalExtension() {
		return;
	}

	public Set<String> actionNames() {
		Set<String> names = new Set<String>{ SEND_LINK };
		names.addAll(EventAttendeeApp.actionNames());
		return names;
	}

	public String run(String actionName, Id personId, Id recordId) {
		if (personId == null || recordId == null) {
			throw new System.IllegalArgumentException('A person and a record are needed');
		}
		if (actionName == SEND_LINK) {
			return sendLink(personId, recordId);
		}
		if (EventAttendeeApp.actionNames().contains(actionName)) {
			// The attendee app's connections, messages and agenda.
			return EventAttendeeApp.run(actionName, personId, recordId);
		}
		throw new System.IllegalArgumentException('Unknown action ' + actionName);
	}

	/**
	 * Emails the person's own registration's current payment link. No checkout is started
	 * here: the portal's integration user makes no callout and queues no job; a registration with
	 * no link yet gets one from the checkout job or from staff.
	 */
	private static String sendLink(Id personId, Id registrationId) {
		List<Event_Registration__c> found = [
			SELECT Id, Contact__c, Contact__r.Email, Payment_Status__c, Payment_Link__c, Status__c
			FROM Event_Registration__c
			WHERE Id = :registrationId AND Contact__c = :personId
			WITH SYSTEM_MODE
		];
		if (found.isEmpty()) {
			throw new System.QueryException('The registration is not this person\'s');
		}
		Event_Registration__c registration = found[0];
		if (
			String.isBlank(registration.Payment_Link__c) ||
			registration.Payment_Status__c == EventPayments.PAID ||
			registration.Status__c == EventRegistrationService.STATUS_CANCELLED
		) {
			return BarnHelp.text('Events', 'Events_Portal_NoPaymentLink');
		}
		return EventPayments.emailLink(registration) == EventTemplateMail.SENT
			? BarnHelp.text('Events', 'Events_Portal_PaymentLinkSent')
			: BarnHelp.text('Events', 'Events_Portal_NoPaymentLink');
	}
}

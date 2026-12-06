/**
 * The one message log (`Message_Log__c`): every thank-you, pledge reminder and other message a
 * module sends a person is one row, with a Kind the module sets. Modules write their own rows;
 * this class holds the rule they share: who must not be emailed.
 *
 * Opt-outs are answered here and nowhere else, so every kind of message obeys the same Email
 * Opt Out. Read in system mode and returned as Ids only: whether a person is emailed must not
 * depend on whether the person pressing Send has field access to Email Opt Out, and nothing read
 * here is shown to them. The Ids come from records the caller already read in user mode.
 */
@NamespaceAccessible
public with sharing class MessageLog {
	/** Which of these contacts have Email Opt Out set. */
	@NamespaceAccessible
	public static Set<Id> optedOutOfEmail(Set<Id> contactIds) {
		return blocked(contactIds, false);
	}

	/**
	 * Which of these contacts cannot be emailed at all: Email Opt Out set, no email address, or
	 * an address that bounced.
	 */
	@NamespaceAccessible
	public static Set<Id> cannotBeEmailed(Set<Id> contactIds) {
		return blocked(contactIds, true);
	}

	private static Set<Id> blocked(Set<Id> contactIds, Boolean unreachableToo) {
		Set<Id> found = new Set<Id>();
		if (contactIds == null || contactIds.isEmpty()) {
			return found;
		}
		List<Contact> people = unreachableToo
			? [
					SELECT Id
					FROM Contact
					WHERE Id IN :contactIds AND (HasOptedOutOfEmail = TRUE OR Email = NULL OR IsEmailBounced = TRUE)
					WITH SYSTEM_MODE
			  ]
			: [SELECT Id FROM Contact WHERE Id IN :contactIds AND HasOptedOutOfEmail = TRUE WITH SYSTEM_MODE];
		for (Contact person : people) {
			found.add(person.Id);
		}
		return found;
	}
}

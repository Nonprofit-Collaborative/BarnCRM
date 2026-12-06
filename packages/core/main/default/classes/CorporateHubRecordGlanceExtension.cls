/**
 * Board Service at a Glance: the card Governance Hub adds to Core's Contact and Account record
 * pages through the record glance seam.
 *
 * For a person: their current board seat (board, role and term end), and how many seats they
 * hold when more than one. For an account: how many current board seats its people (contacts
 * whose Primary Affiliation is the account) hold. Read from the board member records with the
 * viewer's own access, so it is what a report on them shows. A viewer who cannot read board
 * members, and a record with no current seat, gets no card.
 */
@NamespaceAccessible
public with sharing class CorporateHubRecordGlanceExtension implements RecordGlanceExtension {
	@NamespaceAccessible
	public CorporateHubRecordGlanceExtension() {
		// Built by name from Core (RecordGlanceExtensions), so it needs a public constructor.
	}

	public RecordGlance.Card glance(Id recordId) {
		if (recordId == null || !Schema.SObjectType.Board_Member__c.isAccessible()) {
			return null;
		}
		Schema.SObjectType objectType = recordId.getSObjectType();
		try {
			if (objectType == Contact.SObjectType) {
				return personCard(
					[
						SELECT Board__r.Name, toLabel(Role__c), Term_End__c
						FROM Board_Member__c
						WHERE Person__c = :recordId AND Is_Current__c = TRUE
						WITH USER_MODE
						ORDER BY Term_End__c ASC NULLS LAST
						LIMIT 200
					]
				);
			}
			if (objectType == Account.SObjectType) {
				Integer seats = [
					SELECT COUNT()
					FROM Board_Member__c
					WHERE Person__r.Primary_Affiliation__c = :recordId AND Is_Current__c = TRUE
					WITH USER_MODE
				];
				return seats == 0
					? null
					: newCard().addNumber(BarnHelp.text('CorporateHub', 'CorporateHub_Glance_PeopleSeats'), seats);
			}
		} catch (QueryException noAccess) {
			// The viewer cannot read the board fields: no card, rather than an error.
			return null;
		}
		return null;
	}

	private static RecordGlance.Card personCard(List<Board_Member__c> seats) {
		if (seats.isEmpty()) {
			return null;
		}
		Board_Member__c first = seats[0];
		RecordGlance.Card card = newCard()
			.addText(BarnHelp.text('CorporateHub', 'CorporateHub_Glance_Board'), first.Board__r?.Name)
			.addText(Board_Member__c.Role__c.getDescribe().getLabel(), first.Role__c)
			.addDate(Board_Member__c.Term_End__c.getDescribe().getLabel(), first.Term_End__c);
		if (seats.size() > 1) {
			card.addNumber(BarnHelp.text('CorporateHub', 'CorporateHub_Glance_Seats'), seats.size());
		}
		return card;
	}

	private static RecordGlance.Card newCard() {
		return new RecordGlance.Card(
			'corporateHub',
			BarnHelp.text('CorporateHub', 'CorporateHub_Glance_Title'),
			'custom:custom12'
		);
	}
}

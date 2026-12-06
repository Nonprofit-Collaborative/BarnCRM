/**
 * The server side of the glance card on Core's Contact and Account record pages. Core has nothing of its own to show there: it
 * asks every installed module (`RecordGlanceExtension`, registered in each module's catalog row
 * and found through `ModuleExtensions`) and returns their cards in catalog order, so an org with
 * Core alone gets an empty list and the card draws nothing. A module that fails is skipped and
 * logged: the record page must open whatever a module does.
 *
 * Not cacheable on purpose: a module that fails is logged, which a cacheable call could not do,
 * and the figures should move as soon as a gift is saved.
 */
public with sharing class RecordGlanceController {
	@AuraEnabled
	public static List<RecordGlance.Card> getCards(Id recordId) {
		List<RecordGlance.Card> cards = new List<RecordGlance.Card>();
		if (recordId == null) {
			return cards;
		}
		for (Object extension : ModuleExtensions.all(RecordGlanceExtension.class)) {
			try {
				RecordGlance.Card card = ((RecordGlanceExtension) extension).glance(recordId);
				if (card != null) {
					cards.add(card);
				}
			} catch (Exception failed) {
				ErrorLogger.log(failed, 'RecordGlanceController.getCards', recordId);
			}
		}
		return cards;
	}
}

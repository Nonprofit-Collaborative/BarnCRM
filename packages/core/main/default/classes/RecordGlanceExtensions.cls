/**
 * Finds the record glance extensions dependent packages installed, each
 * registered in its module's catalog row (`ModuleExtensions`); their cards show in catalog
 * order. A failure is logged: the record page must open whatever a module does.
 */
@NamespaceAccessible
public with sharing class RecordGlanceExtensions {
	/** Every installed extension, in catalog order. */
	@NamespaceAccessible
	public static List<RecordGlanceExtension> installed() {
		List<RecordGlanceExtension> found = new List<RecordGlanceExtension>();
		for (Object extension : ModuleExtensions.all(RecordGlanceExtension.class)) {
			found.add((RecordGlanceExtension) extension);
		}
		return found;
	}

	/** The cards every installed extension has for one record; a failing one is skipped. */
	public static List<RecordGlance.Card> cardsFor(Id recordId) {
		List<RecordGlance.Card> cards = new List<RecordGlance.Card>();
		if (recordId == null) {
			return cards;
		}
		for (RecordGlanceExtension extension : installed()) {
			try {
				RecordGlance.Card card = extension.glance(recordId);
				if (card != null) {
					cards.add(card);
				}
			} catch (Exception failed) {
				ErrorLogger.log(failed, 'RecordGlanceExtensions.cardsFor', recordId);
			}
		}
		return cards;
	}
}

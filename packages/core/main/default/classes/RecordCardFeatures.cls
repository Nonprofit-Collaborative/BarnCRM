/**
 * Whether the Core features behind the record page cards are on, in one cacheable call that
 * every card wires (perf review P-08). The address, affiliation and relationship cards each
 * asked a method of their own, so a Contact page made three calls for three switches the client
 * cache could not share; the same wire with the same (no) parameters is one request for the
 * page. Each card reads its own key and shows nothing while its feature is off.
 */
public with sharing class RecordCardFeatures {
	public static final String ADDRESSES = 'addresses';
	public static final String AFFILIATIONS = 'affiliations';
	public static final String RELATIONSHIPS = 'relationships';

	/** Each card's feature, by key, true while it is on. */
	@AuraEnabled(cacheable=true)
	public static Map<String, Boolean> states() {
		return new Map<String, Boolean>{
			ADDRESSES => FeatureSwitchService.isOn(FeatureSwitchService.ADDRESSES),
			AFFILIATIONS => FeatureSwitchService.isOn(FeatureSwitchService.AFFILIATIONS),
			RELATIONSHIPS => FeatureSwitchService.isOn(FeatureSwitchService.RELATIONSHIPS)
		};
	}
}

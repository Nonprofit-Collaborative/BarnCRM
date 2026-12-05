/**
 * Whether the Core features behind the record page cards are on, in one cacheable call that
 * every card wires (perf review P-08). The address, affiliation, relationship and engagement
 * cards each asked a method of their own, so a Contact page made four calls for four switches
 * the client cache could not share; the same wire with the same (no) parameters is one request
 * for the page. Each card reads its own key and shows nothing while its feature is off.
 */
public with sharing class RecordCardFeatures {
	public static final String ADDRESSES = 'addresses';
	public static final String AFFILIATIONS = 'affiliations';
	public static final String RELATIONSHIPS = 'relationships';
	public static final String ENGAGEMENT_SCORE = 'engagementScore';

	/** Each card's feature, by key, true while it is on. */
	@AuraEnabled(cacheable=true)
	public static Map<String, Boolean> states() {
		return new Map<String, Boolean>{
			ADDRESSES => FeatureSwitchService.isOn(FeatureSwitchService.ADDRESSES),
			AFFILIATIONS => FeatureSwitchService.isOn(FeatureSwitchService.AFFILIATIONS),
			RELATIONSHIPS => FeatureSwitchService.isOn(FeatureSwitchService.RELATIONSHIPS),
			ENGAGEMENT_SCORE => EngagementScore.isOn()
		};
	}
}

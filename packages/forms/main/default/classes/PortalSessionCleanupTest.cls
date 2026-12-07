/**
 * Portal's pass of the nightly Record Cleanup (P-03): a session that is over goes once more than
 * 30 days old; an active one, and every session of the last 30 days (the last hour's sign-in
 * limits among them), is kept.
 */
@IsTest(testFor='ApexClass:PortalSessionCleanup')
private class PortalSessionCleanupTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith('Portal_Builder_Admin');
	}

	/** The ids the cleanup names now. */
	private static Set<Id> named() {
		Set<Id> ids = new Set<Id>();
		Database.QueryLocatorIterator found = new PortalSessionCleanup().expiredRecords().iterator();
		while (found.hasNext()) {
			ids.add(found.next().Id);
		}
		return ids;
	}

	private static Portal_Session__c session(Id accessId, String stage, Datetime expires, Datetime codeExpires) {
		return new Portal_Session__c(
			Portal_Access__c = accessId,
			Stage__c = stage,
			Token_Hash__c = PortalTokens.hash(String.valueOf(Crypto.getRandomLong())),
			Expires__c = expires,
			Code_Expires__c = codeExpires,
			Attempts__c = 0
		);
	}

	@IsTest
	static void sessionsThatAreOverGoOnlyAfterThirtyDays() {
		System.runAs(TestUsers.adminWith('Portal_Builder_Admin')) {
			Portal__c portal = PortalTestData.portal(PortalAuth.MODE_ANY, PortalAuth.FACTOR_OFF);
			Portal_Access__c access = PortalTestData.access(
				portal,
				PortalTestData.person('Garcia', 'maria.zzcleanup@example.org')
			);
			Datetime now = Datetime.now();
			Datetime past = now.addDays(-40);
			Map<String, Portal_Session__c> sessions = new Map<String, Portal_Session__c>{
				'endedOld' => session(access.Id, PortalAuth.STAGE_ENDED, past, past),
				'expiredOld' => session(access.Id, PortalAuth.STAGE_ACTIVE, now.addDays(-31), past),
				'leftAtCodeOld' => session(access.Id, PortalAuth.STAGE_CODE_SENT, null, past),
				'endedJustInside' => session(access.Id, PortalAuth.STAGE_ENDED, past, past),
				'endedLastHour' => session(access.Id, PortalAuth.STAGE_ENDED, null, now.addMinutes(-5)),
				'activeOld' => session(access.Id, PortalAuth.STAGE_ACTIVE, now.addHours(8), past)
			};
			insert as system sessions.values();
			for (String key : new List<String>{ 'endedOld', 'expiredOld', 'leftAtCodeOld', 'activeOld' }) {
				Test.setCreatedDate(sessions.get(key).Id, now.addDays(-31));
			}
			Test.setCreatedDate(sessions.get('endedJustInside').Id, now.addDays(-29));

			Test.startTest();
			Set<Id> named = named();
			Test.stopTest();

			Assert.isTrue(named.contains(sessions.get('endedOld').Id), 'An Ended session past 30 days goes');
			Assert.isTrue(named.contains(sessions.get('expiredOld').Id), 'A session past its Expires time goes');
			Assert.isTrue(named.contains(sessions.get('leftAtCodeOld').Id), 'A sign-in left at an expired code goes');
			Assert.isFalse(named.contains(sessions.get('endedJustInside').Id), 'An Ended session under 30 days stays');
			Assert.isFalse(
				named.contains(sessions.get('endedLastHour').Id),
				'The last hour, which the limits count, stays'
			);
			Assert.isFalse(named.contains(sessions.get('activeOld').Id), 'An active session stays, whatever its age');
			Assert.areEqual(3, named.size(), 'Only the three that are over and old go');
		}
	}
}

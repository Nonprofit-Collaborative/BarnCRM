/**
 * The end of a merge run reaches every installed module once with the people it kept, and a
 * module that fails is logged and stops neither the others nor the run.
 */
@IsTest(testFor='ApexClass:PersonMergeRun')
private class PersonMergeRunTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	private class Recording implements PersonMergeExtension {
		private final Boolean failing;
		private final List<Set<Id>> calls = new List<Set<Id>>();

		private Recording(Boolean failing) {
			this.failing = failing;
		}

		public void afterMergeRun(Set<Id> survivorIds) {
			calls.add(survivorIds);
			if (failing) {
				throw new IllegalArgumentException('Module upkeep failed');
			}
		}
	}

	@IsTest
	static void theEndOfARunReachesEveryModuleAndSurvivesAFailure() {
		System.runAs(TestUsers.admin()) {
			Recording failing = new Recording(true);
			Recording working = new Recording(false);
			ModuleExtensions.stubForTest(PersonMergeExtension.class, 'Giving', failing, true);
			ModuleExtensions.stubForTest(PersonMergeExtension.class, 'Volunteers', working, true);
			Set<Id> kept = new Set<Id>{ UserInfo.getUserId() };

			Test.startTest();
			PersonMergeRun.finish(kept);
			PersonMergeRun.finish(new Set<Id>());
			PersonMergeRun.finish(null);
			Test.stopTest();

			Assert.areEqual(
				new List<Set<Id>>{ kept },
				failing.calls,
				'Called once, and not for a run that kept nobody'
			);
			Assert.areEqual(
				new List<Set<Id>>{ kept },
				working.calls,
				'The other module\'s failure did not stop this one'
			);
			Test.getEventBus().deliver();
			Assert.areEqual(
				1,
				[
					SELECT COUNT()
					FROM Error_Log__c
					WHERE Context__c = 'Upkeep after a merge run'
					WITH SYSTEM_MODE
				],
				'The failure is in the Error Log'
			);
		}
	}

	@IsTest
	static void aRunIsUnderWayOnlyBetweenItsStartAndItsStop() {
		System.runAs(TestUsers.admin()) {
			Assert.isFalse(PersonMergeRun.isUnderWay());
			PersonMergeRun.start();
			Assert.isTrue(PersonMergeRun.isUnderWay());
			PersonMergeRun.stop();
			Assert.isFalse(PersonMergeRun.isUnderWay());
		}
	}
}

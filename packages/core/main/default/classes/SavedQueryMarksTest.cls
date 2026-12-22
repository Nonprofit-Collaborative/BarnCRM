/**
 * SavedQueryMarks: the `backup` mark on a saved query's document is added, kept through a save,
 * and read, as plain JSON.
 */
// runs-as: deploying user (pure logic: reads and writes JSON text, no DML or SOQL)
@IsTest(testFor='ApexClass:SavedQueryMarks')
private class SavedQueryMarksTest {
	private static final String QUERY = '{"version":1,"object":"Contact","fields":["LastName"]}';

	@IsTest
	static void aMarkedQueryIsABackupSet() {
		String marked = SavedQueryMarks.marked(QUERY);
		Assert.isTrue(SavedQueryMarks.isBackupSet(marked));
		Assert.isFalse(SavedQueryMarks.isBackupSet(QUERY));
		Assert.isFalse(SavedQueryMarks.isBackupSet(''), 'Nothing is no set');
		Assert.isFalse(SavedQueryMarks.isBackupSet('not json'), 'Nor is text that is not JSON');
		Map<String, Object> document = (Map<String, Object>) JSON.deserializeUntyped(marked);
		Assert.areEqual('Contact', document.get('object'), 'The query is kept');
		Assert.areEqual(1, ((Map<String, Object>) document.get(SavedQueryMarks.BACKUP_KEY)).get('version'));
	}

	@IsTest
	static void savingTheQueryAgainKeepsTheStoredMarkScheduleAndAll() {
		String stored = '{"version":1,"object":"Contact","backup":{"version":1,"schedule":"daily"}}';
		String saved = SavedQueryMarks.marked('{"version":1,"object":"Contact","fields":["Email"]}', stored);

		Map<String, Object> document = (Map<String, Object>) JSON.deserializeUntyped(saved);
		Map<String, Object> backup = (Map<String, Object>) document.get(SavedQueryMarks.BACKUP_KEY);
		Assert.areEqual('daily', backup.get('schedule'), 'The schedule is kept');
		Assert.areEqual(new List<Object>{ 'Email' }, document.get('fields'), 'The new query is saved');
	}

	@IsTest
	static void aDocumentWithoutAMarkGetsANewOne() {
		Map<String, Object> backup = SavedQueryMarks.backupOf(new Map<String, Object>{ 'backup' => 'not a map' });
		Assert.areEqual(new Map<String, Object>{ 'version' => 1 }, backup);
	}

	@IsTest
	static void schedulingASetAndChangingAScheduledOneAreToldFromEverythingElse() {
		String fields = '{"version":1,"object":"Contact","fields":["LastName"]';
		String onDemand = fields + ',"backup":{"version":1}}';
		String daily = fields + ',"backup":{"version":1,"schedule":{"frequency":"daily"}}}';
		String weekly = daily.replace('"daily"', '"weekly","weekday":1');
		String wider = daily.replace('"LastName"', '"LastName","Email"');
		String archived = daily.removeEnd('}') + ',"archive":{"frequency":"daily"}}';

		Assert.isTrue(SavedQueryMarks.changesSchedule(null, daily), 'A new scheduled set');
		Assert.isTrue(SavedQueryMarks.changesSchedule(QUERY, daily), 'A query made one');
		Assert.isTrue(SavedQueryMarks.changesSchedule(onDemand, daily), 'A schedule turned on');
		Assert.isTrue(SavedQueryMarks.changesSchedule(daily, weekly), 'Other days');
		Assert.isTrue(SavedQueryMarks.changesSchedule(daily, wider), 'Another query under the schedule');
		Assert.isTrue(
			SavedQueryMarks.changesSchedule(daily, daily.replace('LastName', 'lastname')),
			'Letter case counts'
		);

		Assert.isFalse(SavedQueryMarks.changesSchedule(daily, daily), 'Nothing changed');
		Assert.isFalse(SavedQueryMarks.changesSchedule(daily, archived), 'An archive rule added');
		Assert.isFalse(SavedQueryMarks.changesSchedule(daily, onDemand), 'A schedule taken off');
		Assert.isFalse(SavedQueryMarks.changesSchedule(daily, null), 'A document emptied');
		Assert.isFalse(SavedQueryMarks.changesSchedule(null, onDemand), 'A set run by hand');
		Assert.isFalse(SavedQueryMarks.changesSchedule(null, QUERY), 'A plain query');
		Assert.isFalse(SavedQueryMarks.changesSchedule(null, 'not json'), 'Text that is not JSON never runs');
	}
}

/**
 * One run of an archive rule, as a destination receives it: the saved query, its document, and how many records the
 * person confirmed (a manual run) or the run limit allowed (a scheduled run).
 */
public with sharing class ArchiveRun {
	/** The saved query that is the rule. */
	public Id savedQueryId;
	/** The rule's name as it is now. */
	public String ruleName;
	/** The query document, checked by the caller as the running person. */
	public String queryJson;
	/** The API name of the object the query reads. */
	public String objectName;
	/** The most records this run may move: the typed count, or the count within the run limit. */
	public Integer confirmedCount;
	/** True when the nightly run started it rather than a person. */
	public Boolean scheduled = false;
	/**
	 * When the backup before the run started, or null: a record changed
	 * after it is kept, so every record moved is as its backup holds it. Null means the run's start.
	 */
	public Datetime notChangedAfter;

	public ArchiveRun(Id savedQueryId, String ruleName, String queryJson, String objectName, Integer confirmedCount) {
		this.savedQueryId = savedQueryId;
		this.ruleName = ruleName;
		this.queryJson = queryJson;
		this.objectName = objectName;
		this.confirmedCount = confirmedCount;
	}

	/** True when the rule empties the records each run deletes from the Recycle Bin. */
	public Boolean emptiesRecycleBin() {
		ArchiveRules.Rule rule = ArchiveRules.of(queryJson);
		return rule != null && rule.emptyRecycleBin == true;
	}

	/**
	 * The count Archive by Query takes a second time to empty the Recycle Bin: the confirmed
	 * count when the rule empties it, otherwise null, which leaves the Recycle Bin as it is.
	 */
	public Integer emptyConfirmedCount() {
		return emptiesRecycleBin() ? confirmedCount : null;
	}
}

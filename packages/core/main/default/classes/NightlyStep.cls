/**
 * One step of BarnCRM's nightly run:
 * a key, a label, a time of day and the schedulable that does the work, run with no context.
 * Core builds its own steps in `NightlyJobs`; a module builds its own in its
 * `NightlyStepProvider`. Steps are built fresh each time they are asked for, so `active` reads
 * the settings as they are now.
 *
 * The key is the row its switch and last result are kept on.
 */
@NamespaceAccessible
public with sharing class NightlyStep {
	/** The step's key. */
	@NamespaceAccessible
	public final String key;

	/**
	 * The step's name as an administrator reads it, from a custom label or a help catalog. A
	 * catalog entry is read the first time the name is asked for, so building every step to
	 * find one of them loads no catalog.
	 */
	@NamespaceAccessible
	public String label {
		get {
			if (labelText == null && helpPackage != null) {
				labelText = BarnHelp.text(helpPackage, helpKey);
			}
			return labelText;
		}
		private set;
	}

	private String labelText;
	private final String helpPackage;
	private final String helpKey;

	/** Minutes after midnight: the step's place in the run and the earliest it starts. */
	@NamespaceAccessible
	public final Integer minute;

	/**
	 * Null for a step with no switch of its own (its settings decide what it does); otherwise
	 * the switch's shipped value, used while no switch has been saved.
	 */
	@NamespaceAccessible
	public Boolean switchDefault;

	/** False when a setting the step reads has it off tonight (Seasonal Addresses off, say). */
	@NamespaceAccessible
	public Boolean active = true;

	/** The step's own summary of its last run, when it keeps one, shown on the Nightly Jobs card. */
	@NamespaceAccessible
	public String summary;

	/** True when the card offers Run Now: the step is safe to start by hand at any time. */
	@NamespaceAccessible
	public Boolean canRunNow = false;

	private final Schedulable work;

	/**
	 * @param key the step's key
	 * @param label the step's name, from a custom label
	 * @param hour the hour of its usual time, 0 to 23
	 * @param minute the minute of its usual time
	 * @param work the schedulable whose `execute(null)` starts the step's work
	 */
	@NamespaceAccessible
	public NightlyStep(String key, String label, Integer hour, Integer minute, Schedulable work) {
		this.key = key;
		this.labelText = label;
		this.minute = hour * 60 + minute;
		this.work = work;
	}

	/**
	 * The same, with the name read from a package's help catalog the first time it is asked for.
	 *
	 * @param helpPackage the catalog's package name, as `BarnHelp.text` takes it
	 * @param helpKey the entry that holds the step's name
	 */
	@NamespaceAccessible
	public NightlyStep(String key, String helpPackage, String helpKey, Integer hour, Integer minute, Schedulable work) {
		this.key = key;
		this.helpPackage = helpPackage;
		this.helpKey = helpKey;
		this.minute = hour * 60 + minute;
		this.work = work;
	}

	/** Gives the step an on/off switch of its own, shipped on or off. */
	@NamespaceAccessible
	public NightlyStep withSwitch(Boolean shippedOn) {
		this.switchDefault = shippedOn == true;
		return this;
	}

	/** Has the step run tonight only while `isActive` is true. */
	@NamespaceAccessible
	public NightlyStep activeWhen(Boolean isActive) {
		this.active = isActive == true;
		return this;
	}

	/** Shows the step's own summary of its last run on the Nightly Jobs card. */
	@NamespaceAccessible
	public NightlyStep withSummary(String lastSummary) {
		this.summary = lastSummary;
		return this;
	}

	/** Offers Run Now on the Nightly Jobs card: only for a step safe to repeat at any time. */
	@NamespaceAccessible
	public NightlyStep runnableNow() {
		this.canRunNow = true;
		return this;
	}

	/** True when the step has an on/off switch of its own. */
	@NamespaceAccessible
	public Boolean hasSwitch() {
		return switchDefault != null;
	}

	/**
	 * Starts the step's work. The work may start batch or queueable jobs; the run waits for
	 * them.
	 */
	@NamespaceAccessible
	public void run() {
		work.execute(null);
	}
}

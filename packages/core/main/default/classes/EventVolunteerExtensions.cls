/**
 * Finds the event volunteer extension a module installed, or answers that
 * there is none, which is the ordinary case in an org without Volunteers. Volunteers registers
 * its class in its catalog row (`ModuleExtensions`). A failure is logged: an event page
 * must load whatever a module does.
 */
@NamespaceAccessible
public with sharing class EventVolunteerExtensions {
	/** Whether any module can keep volunteer jobs for an event. */
	@NamespaceAccessible
	public static Boolean isAvailable() {
		return !installed().isEmpty();
	}

	/** The jobs every installed extension keeps for the event, with their shifts. */
	@NamespaceAccessible
	public static List<EventVolunteerJob> jobsFor(String eventKey) {
		List<EventVolunteerJob> jobs = new List<EventVolunteerJob>();
		for (Object extension : installed()) {
			try {
				jobs.addAll(((EventVolunteerExtension) extension).jobsFor(eventKey));
			} catch (Exception failed) {
				ErrorLogger.log(failed, 'EventVolunteerExtensions.jobsFor');
			}
		}
		return jobs;
	}

	/**
	 * Adds a volunteer job through the first installed extension; its failure is the caller's to
	 * report, since the person asked for exactly this.
	 */
	@NamespaceAccessible
	public static Id createJob(String eventKey, String name, String description) {
		return first().createJob(eventKey, name, description);
	}

	/** Adds a shift to a job, through the first installed extension. */
	@NamespaceAccessible
	public static Id createShift(Id jobId, Datetime startTime, Datetime endTime, Integer needed) {
		return first().createShift(jobId, startTime, endTime, needed);
	}

	private static EventVolunteerExtension first() {
		List<Object> found = installed();
		if (found.isEmpty()) {
			throw new System.NoAccessException();
		}
		return (EventVolunteerExtension) found[0];
	}

	private static List<Object> installed() {
		return ModuleExtensions.all(EventVolunteerExtension.class);
	}
}

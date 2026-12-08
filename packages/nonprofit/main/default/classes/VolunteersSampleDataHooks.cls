/**
 * The Volunteers sample set's own steps: VolunteersSampleData.json is loaded and removed by Core's
 * SampleDataFile, and names these actions where a field value cannot say what the module's rules
 * own (SampleDataHook). Registered for the seam in the Volunteers module catalog row.
 *
 * - `attendedHours` (a step, after the sign-ups): an hours entry for each attended sample sign-up
 *   that attendance did not already write. Attendance writes the hours when Volunteer Settings
 *   says so, so the file cannot know which are missing; either way every attended sign-up ends
 *   with exactly one entry, worked on the shift's day for the shift's length.
 * - `profiles` (a step): each sample volunteer's profile (Active, the last two Inactive; since
 *   when; when they are free), so suggestions, nudges and recognition have people to find.
 *   Saved past a duplicate rule that only alerts, as Core saved these people, with partial
 *   success: a person the org's own rules refuse keeps a blank profile rather than stopping the
 *   load.
 * - `decideHours` (a step, last): gives the hours their statuses with the approval verbs: the
 *   newest four stay Submitted, the next two are Rejected with a reason, and the rest are
 *   Approved. The verbs need Manage Volunteers; without it the hours keep the status the save
 *   gave them.
 * - `reopenApprovedHours` (around the hours' removal): reopens the Approved entries of each chunk
 *   before it is deleted, because deleting an Approved entry is refused and nothing stands that
 *   rule down.
 *
 * Every read here is in the loading person's own access (user mode), like the inserts around it.
 */
@NamespaceAccessible
public with sharing class VolunteersSampleDataHooks implements SampleDataHook {
	/** The newest entries left Submitted, and the next ones Rejected; the rest are Approved. */
	private static final Integer LEFT_SUBMITTED = 4;
	private static final Integer LEFT_REJECTED = 2;

	@NamespaceAccessible
	public VolunteersSampleDataHooks() {
		// Built by name from Core (ModuleExtensions), so it needs a public constructor.
		return;
	}

	public Object run(String action, Object input) {
		switch on action {
			when 'attendedHours' {
				attendedHours();
			}
			when 'profiles' {
				profiles();
			}
			when 'decideHours' {
				decideHours();
			}
			when 'reopenApprovedHours' {
				reopenApproved((List<Id>) input);
			}
			when else {
				throw new IllegalArgumentException(action);
			}
		}
		return null;
	}

	private static void attendedHours() {
		Map<Id, Volunteer_Signup__c> attended = new Map<Id, Volunteer_Signup__c>(
			[
				SELECT
					Id,
					Contact__c,
					Volunteer_Shift__c,
					Volunteer_Shift__r.Volunteer_Job__c,
					Volunteer_Shift__r.Start_Time__c,
					Volunteer_Shift__r.End_Time__c
				FROM Volunteer_Signup__c
				WHERE
					Status__c = 'Attended'
					AND Contact__r.Sample_Data__c = TRUE
					AND Volunteer_Shift__r.Volunteer_Job__r.Sample_Data__c = TRUE
				WITH USER_MODE
			]
		);
		attended.keySet().removeAll(VolunteerIntegritySelector.selectSignupsWithHours(attended.keySet()));
		List<Volunteer_Hours__c> hours = new List<Volunteer_Hours__c>();
		for (Volunteer_Signup__c signup : attended.values()) {
			Volunteer_Shift__c shift = signup.Volunteer_Shift__r;
			hours.add(
				new Volunteer_Hours__c(
					Contact__c = signup.Contact__c,
					Volunteer_Shift__c = signup.Volunteer_Shift__c,
					Volunteer_Job__c = shift.Volunteer_Job__c,
					Volunteer_Signup__c = signup.Id,
					Date_Worked__c = ShiftScheduleService.orgDate(shift.Start_Time__c),
					Hours__c = VolunteerSignupService.lengthInHours(shift)
				)
			);
		}
		Database.insert(hours, AccessLevel.USER_MODE);
	}

	/** The sample volunteers (sample people holding a sample skill), in the order of their keys. */
	private static void profiles() {
		List<Contact> people = [
			SELECT Id
			FROM Contact
			WHERE
				Sample_Data__c = TRUE
				AND Id IN (SELECT Contact__c FROM Volunteer_Skill__c WHERE Skill__r.Sample_Data__c = TRUE)
			WITH USER_MODE
			ORDER BY Sample_Data_Key__c NULLS LAST, Id
		];
		List<String> days = 'Saturday,Monday;Wednesday,Tuesday;Thursday,Friday'.split(',');
		Date today = ShiftScheduleService.today();
		Integer count = people.size();
		for (Integer i = 0; i < count; i++) {
			Contact person = people[i];
			person.Volunteer_Status__c = i < count - 2 || count < 5 ? 'Active' : 'Inactive';
			person.Volunteer_Since__c = today.addDays(-120 - 45 * i);
			person.Availability_Days__c = days[Math.mod(i, 4)];
			person.Availability_Times__c = Math.mod(i, 2) == 0 ? 'Morning' : 'Afternoon';
		}
		Database.DMLOptions options = new Database.DMLOptions();
		options.DuplicateRuleHeader.allowSave = true;
		options.OptAllOrNone = false;
		Database.update(people, options, AccessLevel.USER_MODE);
	}

	private static void decideHours() {
		if (!VolunteerHoursService.canManage()) {
			return;
		}
		Set<Id> submitted = new Set<Id>();
		Set<Id> rejected = new Set<Id>();
		Set<Id> approved = new Set<Id>();
		List<Volunteer_Hours__c> hours = [
			SELECT Id
			FROM Volunteer_Hours__c
			WHERE Volunteer_Job__r.Sample_Data__c = TRUE AND Contact__r.Sample_Data__c = TRUE
			WITH USER_MODE
			ORDER BY Date_Worked__c DESC, Id
			LIMIT 10000
		];
		for (Integer i = 0; i < hours.size(); i++) {
			if (i < LEFT_SUBMITTED) {
				submitted.add(hours[i].Id);
			} else if (i < LEFT_SUBMITTED + LEFT_REJECTED) {
				rejected.add(hours[i].Id);
			} else {
				approved.add(hours[i].Id);
			}
		}
		VolunteerHoursService.reopen(submitted);
		if (!rejected.isEmpty()) {
			VolunteerHoursService.reject(
				rejected,
				BarnHelp.text('Volunteers', 'Volunteers_SampleData_RejectionReason')
			);
		}
		VolunteerHoursService.approve(approved);
	}

	/** Reopens the Approved entries among these, before they are deleted; nothing after. */
	private static void reopenApproved(List<Id> hoursIds) {
		Set<Id> approved = new Set<Id>();
		for (
			Volunteer_Hours__c entry : VolunteerHoursSelector.selectForStatusChange(
				new Set<Id>(hoursIds ?? new List<Id>())
			)
		) {
			if (entry.Status__c == VolunteerHoursService.STATUS_APPROVED) {
				approved.add(entry.Id);
			}
		}
		if (!approved.isEmpty()) {
			VolunteerHoursService.reopen(approved);
		}
	}
}

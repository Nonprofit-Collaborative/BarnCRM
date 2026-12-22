/**
 * Public event pages' checks in Org Checkup, in the Settings console. Core finds this class by name
 * (the module catalog's `Extensions__c`).
 *
 * Asked only while an Open or Closed event has Public Page on, of a viewer who may manage
 * settings:
 * - no package that serves public pages (BarnCRM Forms) is installed: the pages cannot be shown;
 * - an Open public event names no registration form: its page shows details only;
 * - Take payment online is on but Payments is turned off or its keys are missing.
 *
 * `@NamespaceAccessible`, public, with a public no-argument constructor, because Core resolves it
 * with `Type.forName`.
 */
@NamespaceAccessible
public with sharing class EventsHealthCheckExtension implements HealthCheckExtension {
	@TestVisible
	private static final String NO_HOST = 'events_public_no_host';
	@TestVisible
	private static final String NO_FORM = 'events_public_no_form';
	@TestVisible
	private static final String PAYMENTS_NOT_READY = 'events_payments_not_ready';
	private static final Set<String> SHOWN_STATUSES = new Set<String>{ 'Open', 'Closed' };

	@NamespaceAccessible
	public EventsHealthCheckExtension() {
		// Built by name from Core (ModuleExtensions), so it needs a public constructor.
	}

	public List<HealthCheckService.Finding> findings() {
		List<HealthCheckService.Finding> found = new List<HealthCheckService.Finding>();
		if (
			!HealthCheckService.canManageSettings() ||
			ModuleManagerService.turnedOff().contains(EventsPostInstall.MODULE_KEY.toLowerCase()) ||
			!Schema.SObjectType.Event__c.isAccessible()
		) {
			return found;
		}
		try {
			addFindings(found);
		} catch (Exception e) {
			found.add(HealthCheckService.checkFailed('events_public', e));
		}
		// Take payment online is on but Payments cannot take the payment.
		if (EventsSettings.onlinePayments() && !EventPayments.takesOnline()) {
			found.add(
				new HealthCheckService.Finding(
					PAYMENTS_NOT_READY,
					BarnHelp.text('Events', 'Events_Health_PaymentsNotReadyTitle'),
					BarnHelp.text('Events', 'Events_Health_PaymentsNotReadyDetail'),
					HealthCheckService.SEVERITY_WARNING,
					HealthCheckService.CATEGORY_SETTINGS
				)
			);
		}
		return found;
	}

	private static void addFindings(List<HealthCheckService.Finding> found) {
		// Read in user mode: an administrator who does not hold the Events sets yet (Finish
		// Setup not run) cannot read these fields, so there is nothing to check for them.
		if (
			!Schema.SObjectType.Event__c.fields.Public_Page__c.isAccessible() ||
			!Schema.SObjectType.Event__c.fields.Status__c.isAccessible() ||
			!Schema.SObjectType.Event__c.fields.Registration_Form_Key__c.isAccessible()
		) {
			return;
		}
		Integer published = 0;
		Integer withoutForm = 0;
		for (Event__c event : [
			SELECT Status__c, Registration_Form_Key__c
			FROM Event__c
			WHERE Public_Page__c = TRUE AND Status__c IN :SHOWN_STATUSES
			WITH USER_MODE
			LIMIT 2000
		]) {
			published++;
			if (event.Status__c == 'Open' && String.isBlank(event.Registration_Form_Key__c)) {
				withoutForm++;
			}
		}
		if (published == 0) {
			return;
		}
		if (!PublicPageExtensions.hostInstalled()) {
			found.add(
				new HealthCheckService.Finding(
					NO_HOST,
					BarnHelp.text('Events', 'Events_Health_PublicNoHostTitle'),
					BarnHelp.text('Events', 'Events_Health_PublicNoHostDetail', new List<Object>{ published }),
					HealthCheckService.SEVERITY_WARNING,
					HealthCheckService.CATEGORY_SETTINGS
				)
			);
		} else if (withoutForm > 0) {
			found.add(
				new HealthCheckService.Finding(
					NO_FORM,
					BarnHelp.text('Events', 'Events_Health_PublicNoFormTitle'),
					BarnHelp.text('Events', 'Events_Health_PublicNoFormDetail', new List<Object>{ withoutForm }),
					HealthCheckService.SEVERITY_INFO,
					HealthCheckService.CATEGORY_SETTINGS
				)
			);
		}
	}
}

/**
 * Payments' checks in Org Checkup, in the Settings console. Core finds this class by name
 * (the module catalog's `Extensions__c`).
 *
 * Asked only while Payments is turned on, of a viewer who may manage settings:
 * - the chosen processor not connected (Check Connection on Payments Setup has not succeeded);
 * - Stripe chosen and connected, but a test call through the `Barn_Stripe` Named Credential
 *   fails now, or its key is for the other mode (a test key in Live, or a live key in Test),
 *   checked only while the transaction has written nothing, since a callout after a write fails;
 * - processing not scheduled (fix: schedule it as the viewer);
 * - received events waiting over an hour;
 * - the receiver reached its hourly cap in the last day.
 *
 * The Site itself (an active Site to receive processor events, and its guest user's
 * `Payments_Webhook_Guest`, which receives events and holds the credential access a public page's
 * checkout needs) is Core's one check for every public feature: this class tells Core, through
 * `PublicSiteExtension`, that Payments needs it.
 *
 * `@NamespaceAccessible`, public, with a public no-argument constructor, because Core resolves it
 * with `Type.forName`.
 */
@NamespaceAccessible
public with sharing class PaymentsHealthCheckExtension implements HealthCheckExtension, HealthCheckFixExtension, PublicSiteExtension {
	@TestVisible
	private static final String FIX_SCHEDULE = 'payments_processing';
	public static final String GUEST_PERMISSION_SET = 'Payments_Webhook_Guest';
	private static final Integer WAIT_MINUTES = 60;

	@NamespaceAccessible
	public PaymentsHealthCheckExtension() {
		// Built by name from Core (HealthCheckExtensions), so it needs a public constructor.
	}

	public List<HealthCheckService.Finding> findings() {
		List<HealthCheckService.Finding> found = new List<HealthCheckService.Finding>();
		if (
			!HealthCheckService.canManageSettings() ||
			ModuleManagerService.turnedOff().contains(PaymentsPostInstall.MODULE_KEY.toLowerCase()) ||
			!Schema.SObjectType.Payment_Event__c.isAccessible()
		) {
			return found;
		}
		try {
			addFindings(found);
		} catch (Exception e) {
			found.add(HealthCheckService.checkFailed('payments', e));
		}
		return found;
	}

	/** The receiver's guest permission set, for Core's Site check. */
	public String guestPermissionSet() {
		return GUEST_PERMISSION_SET;
	}

	/**
	 * True while Payments is installed and on (Core skips a module turned off): processors send
	 * their news to the Site whatever is set up yet.
	 */
	public Boolean servesPublicPages() {
		return true;
	}

	private static void addFindings(List<HealthCheckService.Finding> found) {
		String processor = PaymentService.defaultProcessor();
		if (!PaymentService.isReady(processor)) {
			found.add(
				finding(
					'payments_keys_missing',
					BarnHelp.text('Payments', 'Payments_Health_KeysMissingTitle'),
					BarnHelp.text('Payments', 'Payments_Health_KeysMissingDetail', new List<Object>{ processor }),
					HealthCheckService.SEVERITY_WARNING
				)
			);
		}
		addStripeCheck(found, processor);
		if (!PaymentEventProcessor.isScheduled()) {
			found.add(
				finding(
						FIX_SCHEDULE,
						BarnHelp.text('Payments', 'Payments_Health_NotScheduledTitle'),
						BarnHelp.text('Payments', 'Payments_Health_NotScheduledDetail'),
						HealthCheckService.SEVERITY_WARNING
					)
					.withScope(scopeOf(FIX_SCHEDULE))
					.withFix(labelOf(FIX_SCHEDULE), HealthCheckService.FIX_ACTION_PREFIX + FIX_SCHEDULE)
			);
		}
		Datetime before = Datetime.now().addMinutes(-WAIT_MINUTES);
		if (
			[
				SELECT COUNT()
				FROM Payment_Event__c
				WHERE Status__c = 'Received' AND CreatedDate < :before
				WITH USER_MODE
			] > 0
		) {
			found.add(
				finding(
					'payments_waiting',
					BarnHelp.text('Payments', 'Payments_Health_WaitingTitle'),
					BarnHelp.text('Payments', 'Payments_Health_WaitingDetail'),
					HealthCheckService.SEVERITY_WARNING
				)
			);
		}
		Datetime capHit = PaymentService.capHitAt();
		if (capHit != null && capHit > Datetime.now().addHours(-24)) {
			found.add(
				finding(
					'payments_cap_reached',
					BarnHelp.text('Payments', 'Payments_Health_CapReachedTitle'),
					BarnHelp.text('Payments', 'Payments_Health_CapReachedDetail'),
					HealthCheckService.SEVERITY_WARNING
				)
			);
		}
	}

	/**
	 * A live test call through the `Barn_Stripe` Named Credential while Stripe is the chosen,
	 * connected processor: the credential no longer works (error), or the key is for the other
	 * mode (error). Made only in a person's own request: skipped after a write in this
	 * transaction and in jobs, where a callout would fail for reasons that are not Stripe's.
	 */
	private static void addStripeCheck(List<HealthCheckService.Finding> found, String processor) {
		if (
			processor != PaymentService.STRIPE ||
			!PaymentService.isReady(processor) ||
			Limits.getDmlStatements() > 0 ||
			System.isBatch() ||
			System.isScheduled() ||
			System.isFuture() ||
			System.isQueueable()
		) {
			return;
		}
		PaymentStripe.Connection connection = PaymentStripe.checkConnection();
		if (!connection.ok) {
			found.add(
				finding(
					'payments_connection_failed',
					BarnHelp.text('Payments', 'Payments_Health_ConnectionFailedTitle'),
					BarnHelp.text(
						'Payments',
						'Payments_Health_ConnectionFailedDetail',
						new List<Object>{
							'Stripe',
							connection.statusCode == null
								? connection.failure?.getMessage()
								: String.valueOf(connection.statusCode)
						}
					),
					HealthCheckService.SEVERITY_ERROR
				)
			);
		} else if (connection.live != (PaymentService.mode() == PaymentService.LIVE)) {
			found.add(
				finding(
					'payments_mode_mismatch',
					BarnHelp.text('Payments', 'Payments_Health_ModeMismatchTitle'),
					BarnHelp.text(
						'Payments',
						'Payments_Health_ModeMismatchDetail',
						new List<Object>{ PaymentService.mode() }
					),
					HealthCheckService.SEVERITY_ERROR
				)
			);
		}
	}

	private static HealthCheckService.Finding finding(String key, String title, String detail, String severity) {
		return new HealthCheckService.Finding(key, title, detail, severity, HealthCheckService.CATEGORY_SETTINGS);
	}

	public List<String> fixScope(String fixKey) {
		return scopeOf(fixKey);
	}

	public String fixLabel(String fixKey) {
		return labelOf(fixKey);
	}

	private static List<String> scopeOf(String fixKey) {
		return fixKey == FIX_SCHEDULE ? new List<String>{ PaymentEventProcessor.JOB_NAME } : null;
	}

	private static String labelOf(String fixKey) {
		return fixKey == FIX_SCHEDULE ? BarnHelp.text('Payments', 'Payments_Health_NotScheduledFix') : null;
	}

	public String runFix(String fixKey, List<String> scope) {
		if (fixKey != FIX_SCHEDULE) {
			return null;
		}
		PaymentEventProcessor.schedule();
		return BarnHelp.text('Payments', 'Payments_Health_NotScheduledDone');
	}
}

/**
 * The Health Check questions about what this org is: what is installed alongside BarnCRM,
 * which coexistence mode that implies, and whether the settings match it.
 *
 *
 * These checks are the ones that run for everybody, because none of them asks a question
 * about other people. HealthCheckService.steps() decides the order they are read in; this
 * class decides what each of them says.
 *
 * Every finding carries the same keys, severities, categories, labels and fix targets that
 * HealthCheckService reports.
 */
public with sharing class HealthCheckOrgShapeChecks {
	/**
	 * An Apex class BarnCRM Nonprofit ships, used to tell whether Gift Transaction Sync (in its
	 * Fundraising area, with the other gift syncs) is installed without referencing it at
	 * compile time. It is the class Core already discovers for Fundraising's Health Check
	 * findings (the module catalog's `Extensions__c`), so the name is a contract the package
	 * keeps anyway: BarnCRM Nonprofit installed means the gift syncs are.
	 */
	private static final String GIFT_SYNC_MARKER_CLASS = 'GivingHealthCheckExtension';
	/** The module catalog key of the Fundraising area, which holds the gift syncs. */
	private static final String GIFT_SYNC_MODULE = 'Giving';

	/** Set by tests to see BarnCRM Nonprofit as installed (true) or absent (false) without it. */
	@TestVisible
	private static Boolean giftSyncInstalledOverride;

	/** Whether BarnCRM Nonprofit is installed, looked up once per transaction. */
	private static Boolean giftSyncInstalled;

	/** What this org has installed, and the mode that shape recommends. */
	public class OrgShapeCheck implements HealthCheckService.Check {
		public HealthCheckService.Finding run() {
			return orgShapeFinding(OrgShapeDetector.detect());
		}
	}

	/** Whether the coexistence mode in settings is the one the org shape recommends. */
	public class CoexistenceModeCheck implements HealthCheckService.Check {
		public HealthCheckService.Finding run() {
			return coexistenceModeFinding();
		}
	}

	/** Whether household membership can work at all in a Person Accounts org. */
	public class MembershipModeCheck implements HealthCheckService.Check {
		public HealthCheckService.Finding run() {
			return membershipModeFinding(OrgShapeDetector.detect());
		}
	}

	/** Whether household membership exists that the way of belonging in force cannot see. */
	public class MembershipDataCheck implements HealthCheckService.Check {
		public HealthCheckService.Finding run() {
			return membershipDataFinding();
		}
	}

	/** Whether a new person in junction mode is actually given a household. */
	public class HouseholdCreationCheck implements HealthCheckService.Check {
		public HealthCheckService.Finding run() {
			return householdCreationFinding();
		}
	}

	/** Household Upkeep is on while NPSP households are still in use. */
	public class NpspUpkeepOverlapCheck implements HealthCheckService.Check {
		public HealthCheckService.Finding run() {
			return npspUpkeepOverlapFinding();
		}
	}

	/**
	 * Household Upkeep was switched on, and NPSP households came into use afterwards (NPSP
	 * installed, or its Household Account model chosen). Turning Upkeep on is refused while
	 * NPSP households are in use, but nothing re-checks later, so both packages would make
	 * a household for the same person. A warning: the fix is to adopt the households, on the
	 * Migration Assistant tab while the Migration package is installed, or to turn Households
	 * off on the General page, where the button goes without that package.
	 */
	private static HealthCheckService.Finding npspUpkeepOverlapFinding() {
		if (
			!FeatureSwitchService.isOn(FeatureSwitchService.HOUSEHOLD_UPKEEP) || !NpspHouseholdSource.householdsInUse()
		) {
			return null;
		}
		HealthCheckService.Finding finding = new HealthCheckService.Finding(
			'npsp_upkeep_overlap',
			System.Label.Core_HealthCheck_NpspUpkeepOverlapTitle,
			BarnHelp.text('Core', 'Core_HealthCheck_NpspUpkeepOverlapDetail'),
			HealthCheckService.SEVERITY_WARNING,
			HealthCheckService.CATEGORY_SETTINGS
		);
		if (IntegrationAppService.migrationInstalled()) {
			return finding.withFix(
				System.Label.Core_HealthCheck_NpspUpkeepOverlapFix,
				'/lightning/n/' + NamespaceUtil.qualify(MIGRATION_TAB)
			);
		}
		return finding.withFix(
			BarnHelp.text('Core', 'Core_HealthCheck_NpspUpkeepOverlapFixSettings'),
			HealthCheckService.SECTION_GENERAL
		);
	}

	/** The Migration package's tab, where Adopt NPSP Households is. */
	@TestVisible
	private static final String MIGRATION_TAB = 'Migration_Assistant';

	/** Another installed product does the work of a BarnCRM module. */
	public class OverlappingAppsCheck implements HealthCheckService.Check {
		public HealthCheckService.Finding run() {
			return overlappingAppsFinding();
		}
	}

	/**
	 * Every installed product that overlaps a BarnCRM module (`IntegrationAppService`), in one
	 * information finding: use one or the other for the same records. Only an installed product is
	 * ever named, so an org with none hears nothing. While the Migration package is installed the
	 * fix opens the Migration Assistant, which lists the kits that move such a product's records
	 * into BarnCRM.
	 */
	@TestVisible
	private static HealthCheckService.Finding overlappingAppsFinding() {
		List<IntegrationAppService.Overlap> overlaps = IntegrationAppService.installedOverlaps();
		if (overlaps.isEmpty()) {
			return null;
		}
		List<String> lines = new List<String>();
		for (IntegrationAppService.Overlap overlap : overlaps) {
			lines.add(
				BarnHelp.text(
					'Core',
					'Core_HealthCheck_OverlappingAppsLine',
					new List<Object>{ overlap.name, overlap.relatedModule }
				)
			);
		}
		HealthCheckService.Finding finding = new HealthCheckService.Finding(
			'overlapping_apps',
			BarnHelp.text('Core', 'Core_HealthCheck_OverlappingAppsTitle'),
			BarnHelp.text(
				'Core',
				'Core_HealthCheck_OverlappingAppsDetail',
				new List<Object>{ String.join(lines, '; ') }
			),
			HealthCheckService.SEVERITY_INFO,
			HealthCheckService.CATEGORY_ORG_SHAPE
		);
		if (IntegrationAppService.migrationInstalled()) {
			finding.withFix(
				BarnHelp.text('Core', 'Core_HealthCheck_OverlappingAppsFix'),
				'/lightning/n/' + NamespaceUtil.qualify(MIGRATION_TAB)
			);
		}
		return finding;
	}

	/** How many households here are already the Nonprofit Cloud native ones. */
	public class NativeHouseholdsCheck implements HealthCheckService.Check {
		public HealthCheckService.Finding run() {
			return nativeHouseholdsFinding(OrgShapeDetector.detect());
		}
	}

	/** How many Accounts are a native household and a BarnCRM household at once. */
	public class NativeHouseholdCollisionCheck implements HealthCheckService.Check {
		public HealthCheckService.Finding run() {
			return nativeHouseholdCollisionFinding();
		}
	}

	/**
	 * Whether an org with Industries objects has BarnCRM Nonprofit, whose Fundraising area
	 * holds Gift Transaction Sync. Asked only in the Nonprofit Edition.
	 */
	public class GiftSyncCheck implements HealthCheckService.Check {
		public HealthCheckService.Finding run() {
			return giftSyncFinding(OrgShapeDetector.detect());
		}
	}

	/** Whether this org runs multi-currency, which v1 does not support. */
	public class MultiCurrencyCheck implements HealthCheckService.Check {
		public HealthCheckService.Finding run() {
			return multiCurrencyFinding(OrgShapeDetector.detect());
		}
	}

	/**
	 * What was found, as a sentence an administrator can read out loud.
	 *
	 * @param shape the detected org shape, or null when it could not be read
	 * @return the sentence, never blank
	 */
	public static String detectedSummary(OrgShapeDetector.OrgShape shape) {
		if (shape == null) {
			return System.Label.Core_HealthCheck_NothingDetected;
		}

		List<String> detected = new List<String>();
		if (shape.getHasPersonAccounts() == true) {
			detected.add(System.Label.Core_HealthCheck_PersonAccountsDetected);
		}
		if (shape.getHasIndustriesNonprofit() == true) {
			detected.add(System.Label.Core_HealthCheck_IndustriesDetected);
		}
		if (shape.getHasNpsp() == true) {
			detected.add(System.Label.Core_HealthCheck_NpspDetected);
		}
		if (shape.getHasSalesCloudObjects() == true) {
			detected.add(System.Label.Core_HealthCheck_SalesObjectsDetected);
		}
		if (detected.isEmpty()) {
			return System.Label.Core_HealthCheck_NothingDetected;
		}
		return String.join(detected, '. ') + '.';
	}

	private static HealthCheckService.Finding orgShapeFinding(OrgShapeDetector.OrgShape shape) {
		String recommended = OrgShapeDetector.recommendedCoexistenceMode();
		String detail = String.format(
			BarnHelp.text('Core', 'Core_HealthCheck_OrgShapeDetail'),
			new List<Object>{ detectedSummary(shape), HealthCheckService.modeLabel(recommended) }
		);
		return new HealthCheckService.Finding(
			'org_shape',
			System.Label.Core_HealthCheck_OrgShapeTitle,
			detail,
			HealthCheckService.SEVERITY_INFO,
			HealthCheckService.CATEGORY_ORG_SHAPE
		);
	}

	private static HealthCheckService.Finding coexistenceModeFinding() {
		String recommended = OrgShapeDetector.recommendedCoexistenceMode();
		String current = CoexistenceService.getCurrentMode();

		if (String.isBlank(current)) {
			String detail = String.format(
				BarnHelp.text('Core', 'Core_HealthCheck_ModeUnsetDetail'),
				new List<Object>{
					HealthCheckService.modeLabel(CoexistenceService.MODE_STANDALONE),
					HealthCheckService.modeLabel(recommended)
				}
			);
			return new HealthCheckService.Finding(
					'coexistence_mode_unset',
					System.Label.Core_HealthCheck_ModeUnsetTitle,
					detail,
					HealthCheckService.SEVERITY_WARNING,
					HealthCheckService.CATEGORY_ORG_SHAPE
				)
				.withFix(
					System.Label.Core_HealthCheck_UseRecommendedButton,
					HealthCheckService.FIX_APPLY_RECOMMENDED_MODE
				);
		}

		if (!current.equals(recommended)) {
			String detail = String.format(
				BarnHelp.text('Core', 'Core_HealthCheck_ModeMismatchDetail'),
				new List<Object>{ HealthCheckService.modeLabel(current), HealthCheckService.modeLabel(recommended) }
			);
			return new HealthCheckService.Finding(
					'coexistence_mode_mismatch',
					System.Label.Core_HealthCheck_ModeMismatchTitle,
					detail,
					HealthCheckService.SEVERITY_WARNING,
					HealthCheckService.CATEGORY_ORG_SHAPE
				)
				.withFix(
					System.Label.Core_HealthCheck_UseRecommendedButton,
					HealthCheckService.FIX_APPLY_RECOMMENDED_MODE
				);
		}

		String matchDetail = String.format(
			BarnHelp.text('Core', 'Core_HealthCheck_ModeMatchDetail'),
			new List<Object>{ HealthCheckService.modeLabel(current) }
		);
		return new HealthCheckService.Finding(
			'coexistence_mode_match',
			System.Label.Core_HealthCheck_ModeMatchTitle,
			matchDetail,
			HealthCheckService.SEVERITY_INFO,
			HealthCheckService.CATEGORY_ORG_SHAPE
		);
	}

	/**
	 * Person Accounts with the simple way of belonging. An org that has never chosen a way
	 * of belonging is told, as an error, that the simple default does not fit. An org whose
	 * administrator chose the simple way on purpose is left alone while everyone is stored
	 * as a contact, and warned, with the count, once people stored as accounts appear: those
	 * people cannot join a household the simple way.
	 */
	private static HealthCheckService.Finding membershipModeFinding(OrgShapeDetector.OrgShape shape) {
		if (shape == null || shape.getHasPersonAccounts() != true) {
			return null;
		}
		if (CoexistenceService.MEMBERSHIP_JUNCTION.equals(CoexistenceService.getMembershipMode())) {
			return null;
		}

		if (!CoexistenceService.membershipModeChosen()) {
			return new HealthCheckService.Finding(
					'membership_mode_person_accounts',
					System.Label.Core_HealthCheck_MembershipTitle,
					BarnHelp.text('Core', 'Core_HealthCheck_MembershipDetail'),
					HealthCheckService.SEVERITY_ERROR,
					HealthCheckService.CATEGORY_ORG_SHAPE
				)
				.withFix(System.Label.Core_HealthCheck_MembershipFix, HealthCheckService.FIX_APPLY_JUNCTION_MEMBERSHIP);
		}

		Integer asAccounts = CoexistenceService.countPeopleStoredAsAccounts(OrgShapeSelector.NATIVE_COUNT_CAP + 1);
		if (asAccounts <= 0) {
			return null;
		}
		List<Object> count = new List<Object>{ cappedCount(asAccounts) };
		return new HealthCheckService.Finding(
				'membership_mode_people_as_accounts',
				HealthCheckService.forCount(
					asAccounts,
					System.Label.Core_HealthCheck_PeopleAsAccountsTitleOne,
					System.Label.Core_HealthCheck_PeopleAsAccountsTitle,
					count
				),
				HealthCheckService.forCount(
					asAccounts,
					BarnHelp.text('Core', 'Core_HealthCheck_PeopleAsAccountsDetailOne'),
					BarnHelp.text('Core', 'Core_HealthCheck_PeopleAsAccountsDetail'),
					count
				),
				HealthCheckService.SEVERITY_WARNING,
				HealthCheckService.CATEGORY_ORG_SHAPE
			)
			.withFix(System.Label.Core_HealthCheck_MembershipFix, HealthCheckService.FIX_APPLY_JUNCTION_MEMBERSHIP);
	}

	/**
	 * Household membership the way of belonging in force cannot see. The settings write
	 * refuses the switch that would cause this, so it is reached only by data that arrived
	 * another way: a membership record loaded into an org on the simple way, or a person
	 * linked straight to a household in an org on the flexible way. It is an error because
	 * it is silent otherwise: the households simply read as empty, or the people as
	 * belonging nowhere, and nothing else says why.
	 */
	private static HealthCheckService.Finding membershipDataFinding() {
		Boolean junction = CoexistenceService.MEMBERSHIP_JUNCTION.equals(CoexistenceService.getMembershipMode());
		Integer unseen = junction
			? CoexistenceService.countPeopleLinkedWithoutMembershipRecords()
			: CoexistenceService.countPeopleWithMembershipRecords();
		if (unseen <= 0) {
			return null;
		}

		List<Object> count = new List<Object>{ String.valueOf(unseen) };
		String detail = junction
			? HealthCheckService.forCount(
					unseen,
					BarnHelp.text('Core', 'Core_HealthCheck_MembershipHiddenByJunctionDetailOne'),
					BarnHelp.text('Core', 'Core_HealthCheck_MembershipHiddenByJunctionDetail'),
					count
			  )
			: HealthCheckService.forCount(
					unseen,
					BarnHelp.text('Core', 'Core_HealthCheck_MembershipHiddenByContactDetailOne'),
					BarnHelp.text('Core', 'Core_HealthCheck_MembershipHiddenByContactDetail'),
					count
			  );
		return new HealthCheckService.Finding(
				'membership_data_hidden',
				System.Label.Core_HealthCheck_MembershipHiddenTitle,
				detail,
				HealthCheckService.SEVERITY_ERROR,
				HealthCheckService.CATEGORY_SETTINGS
			)
			.withFix(System.Label.Core_HealthCheck_MembershipHiddenFix, HealthCheckService.SECTION_PEOPLE);
	}

	/**
	 * The state this finding exists for: household membership is on the junction, and
	 * automatic creation is off, so no new person gets a household and nothing else says so.
	 *
	 *
	 * It is an error rather than a warning because it is silent by construction. Nothing
	 * fails, nothing is logged, and the damage is only visible later, in the people saved
	 * while it was true. Only junction mode is reported: contact mode with automatic
	 * creation off still leaves the household field on the person, where its being empty is
	 * there to see, and junction mode has no such field to notice.
	 */
	private static HealthCheckService.Finding householdCreationFinding() {
		if (!CoexistenceService.MEMBERSHIP_JUNCTION.equals(CoexistenceService.getMembershipMode())) {
			return null;
		}
		if (SettingsService.flag(SettingsService.CORE_SETTINGS_OBJECT, 'Auto_Create_Households__c')) {
			return null;
		}

		return new HealthCheckService.Finding(
				'household_creation_disabled',
				System.Label.Core_HealthCheck_NoHouseholdCreationTitle,
				BarnHelp.text('Core', 'Core_HealthCheck_NoHouseholdCreationDetail'),
				HealthCheckService.SEVERITY_ERROR,
				HealthCheckService.CATEGORY_SETTINGS
			)
			.withFix(
				System.Label.Core_HealthCheck_NoHouseholdCreationFix,
				HealthCheckService.FIX_ENABLE_AUTOMATIC_HOUSEHOLDS
			);
	}

	/**
	 * How many households here are already the Salesforce Nonprofit Cloud way: an Account
	 * carrying a native household group. Informational, because it is not a problem, it is
	 * mutual exclusion working: BarnCRM leaves these
	 * households alone rather than renaming, re-greeting, or re-addressing them.
	 */
	private static HealthCheckService.Finding nativeHouseholdsFinding(OrgShapeDetector.OrgShape shape) {
		if (shape == null || shape.getHasNativeHouseholdGroups() != true) {
			return null;
		}
		String detail = shape.getNativeHouseholdGroupCount() != null
			? HealthCheckService.forCount(
					shape.getNativeHouseholdGroupCount(),
					BarnHelp.text('Core', 'Core_HealthCheck_NativeHouseholdsDetailOne'),
					BarnHelp.text('Core', 'Core_HealthCheck_NativeHouseholdsDetail'),
					new List<Object>{ cappedCount(shape.getNativeHouseholdGroupCount()) }
			  )
			: BarnHelp.text('Core', 'Core_HealthCheck_NativeHouseholdsUnknownDetail');
		return new HealthCheckService.Finding(
			'native_households',
			System.Label.Core_HealthCheck_NativeHouseholdsTitle,
			detail,
			HealthCheckService.SEVERITY_INFO,
			HealthCheckService.CATEGORY_ORG_SHAPE
		);
	}

	/**
	 * How many Accounts carry a native Nonprofit Cloud household group and the BarnCRM
	 * Household record type at once, the collision mutual exclusion exists to prevent.
	 * A warning, unlike the informational count above:
	 * such an Account is one where BarnCRM used to write the name, greetings, or
	 * address before this guard, and an administrator should look at it.
	 */
	private static HealthCheckService.Finding nativeHouseholdCollisionFinding() {
		Integer collisions = HouseholdSelector.nativeHouseholdCollisionCount();
		if (collisions == null || collisions <= 0) {
			return null;
		}
		List<Object> count = new List<Object>{ String.valueOf(collisions) };
		return new HealthCheckService.Finding(
			'native_household_collision',
			HealthCheckService.forCount(
				collisions,
				System.Label.Core_HealthCheck_NativeHouseholdCollisionTitleOne,
				System.Label.Core_HealthCheck_NativeHouseholdCollisionTitle,
				count
			),
			HealthCheckService.forCount(
				collisions,
				BarnHelp.text('Core', 'Core_HealthCheck_NativeHouseholdCollisionDetailOne'),
				BarnHelp.text('Core', 'Core_HealthCheck_NativeHouseholdCollisionDetail'),
				count
			),
			HealthCheckService.SEVERITY_WARNING,
			HealthCheckService.CATEGORY_ORG_SHAPE
		);
	}

	private static HealthCheckService.Finding giftSyncFinding(OrgShapeDetector.OrgShape shape) {
		if (shape == null || shape.getHasIndustriesNonprofit() != true) {
			return null;
		}
		// Only an edition whose module catalog offers Fundraising is told about the syncs.
		if (!ModuleDetectionService.isOffered(GIFT_SYNC_MODULE) || isGiftSyncInstalled()) {
			return null;
		}

		return new HealthCheckService.Finding(
			'gift_sync_absent',
			System.Label.Core_HealthCheck_GiftSyncMissingTitle,
			BarnHelp.text('Core', 'Core_HealthCheck_GiftSyncMissingDetail'),
			HealthCheckService.SEVERITY_INFO,
			HealthCheckService.CATEGORY_ORG_SHAPE
		);
	}

	private static Boolean isGiftSyncInstalled() {
		if (giftSyncInstalledOverride != null) {
			return giftSyncInstalledOverride;
		}
		if (giftSyncInstalled == null) {
			giftSyncInstalled = classExists(GIFT_SYNC_MARKER_CLASS);
		}
		return giftSyncInstalled;
	}

	/** Whether an Apex class of this name is visible (`NamespaceUtil.resolveType`). */
	@TestVisible
	private static Boolean classExists(String className) {
		return NamespaceUtil.resolveType(className) != null;
	}

	private static HealthCheckService.Finding multiCurrencyFinding(OrgShapeDetector.OrgShape shape) {
		if (shape == null || shape.getIsMultiCurrency() != true) {
			return null;
		}

		return new HealthCheckService.Finding(
			'multi_currency',
			System.Label.Core_HealthCheck_MultiCurrencyTitle,
			BarnHelp.text('Core', 'Core_HealthCheck_MultiCurrencyDetail'),
			HealthCheckService.SEVERITY_WARNING,
			HealthCheckService.CATEGORY_LICENSES
		);
	}

	/**
	 * A count as a finding shows it. The counts stop one above the cap (a large org is not
	 * counted row by row), and a count past the cap reads "More than" the cap.
	 */
	@TestVisible
	private static String cappedCount(Integer count) {
		Integer cap = OrgShapeSelector.NATIVE_COUNT_CAP;
		if (count != null && count > cap) {
			return String.format(System.Label.Core_HealthCheck_OrphansMoreThan, new List<Object>{ cap.format() });
		}
		return String.valueOf(count);
	}
}

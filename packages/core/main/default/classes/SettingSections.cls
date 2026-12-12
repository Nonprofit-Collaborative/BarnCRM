/**
 * The names of Core's own BarnCRM Settings sections and boxes, for Core code that links to one.
 *
 * Each Setting Definition row says where it sits: its section (`Section__c`), the group that
 * section is listed under (`Group__c`), and the box it shows in on that page (`Box__c`). The
 * section's icon and place in its group ride on any one of its rows (`Section_Icon__c`,
 * `Section_Order__c`). So a module places its own settings with its own rows, and Core names
 * no module's section here. A link may name a section or a box: the console opens the page
 * the box is on and scrolls to it.
 */
@NamespaceAccessible
public with sharing class SettingSections {
	@NamespaceAccessible
	public static final String GENERAL = 'General';
	/** The BarnCRM modules: the one place a module is installed and opened from. */
	@NamespaceAccessible
	public static final String MODULES = 'Modules';
	/** People, households and relationships on one page. */
	public static final String PEOPLE_AND_HOUSEHOLDS = 'People and Households';
	/** A box of People and Households: what happens to households as people come and go. */
	@NamespaceAccessible
	public static final String HOUSEHOLDS = 'Households';
	/** A box of People and Households: how a person belongs to a household. */
	@NamespaceAccessible
	public static final String PEOPLE = 'People';
	/** A box of People and Households: the naming patterns and their preview. */
	public static final String HOUSEHOLD_NAMES = 'Household Names and Greetings';
	/** A box of People and Households: the reciprocal relationship upkeep. */
	@NamespaceAccessible
	public static final String RELATIONSHIPS = 'Relationships';
	/** The Duplicate Manager tool's settings and the way into its tab. */
	public static final String DUPLICATE_MATCHING = 'Duplicate Manager';
	/** The way into the Automation tab, where every automation switch is. */
	@NamespaceAccessible
	public static final String AUTOMATION = 'Automation';
	/** The error digest and the way into the Error Log tab. */
	public static final String ERROR_LOG = 'Error Log';
	@NamespaceAccessible
	public static final String ACCESS = 'Access';
	@NamespaceAccessible
	public static final String HEALTH = 'Org Checkup';
	/** The Data Manager switch and its import tools: Super Importer, Record Finder, Bulk Editor, Bulk Delete. */
	@NamespaceAccessible
	public static final String IMPORTING = 'Data Manager';
	/** Field History and Restore: its switch, in the Data group. */
	public static final String FIELD_HISTORY = 'Field History';
	@NamespaceAccessible
	public static final String ORGANIZATION = 'Organization';
	@NamespaceAccessible
	public static final String ADDRESSES = 'Addresses';
	/** Other products that complement or overlap BarnCRM, listed and linked, never depended on. */
	@NamespaceAccessible
	public static final String INTEGRATIONS = 'Integrations';
	/**
	 * The box on Core's pages that holds batch sizes, run limits and keep-for-days values: shown
	 * last on its page and closed until opened, still searchable and changeable. A module page
	 * may name its own box of the same kind (the console's CLOSED_BOXES).
	 */
	public static final String LIMITS_AND_RETENTION = 'Limits and Retention';

	/**
	 * True when a shipped Setting Definition row names this section or box, ignoring case and
	 * spacing, so a link to it lands on a page the console can show.
	 */
	public static Boolean isKnown(String name) {
		if (String.isBlank(name)) {
			return false;
		}
		String wanted = name.trim().toLowerCase();
		for (Setting_Definition__mdt row : SettingDefinitionSelector.getAllShortFields()) {
			for (String place : new List<String>{ row.Section__c, row.Box__c }) {
				if (String.isNotBlank(place) && place.trim().toLowerCase() == wanted) {
					return true;
				}
			}
		}
		return false;
	}
}

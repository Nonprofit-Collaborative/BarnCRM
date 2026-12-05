/**
 * The organization's mailing address: six settings (street, street 2, city, state, postal code,
 * country) read and printed in one place.
 *
 * Giving receipts and Volunteers letters print the address through here, so every document
 * writes it the same way. The address may be blank. Once any part is filled in, street, city,
 * state and postal code are all required; street 2 and country stay
 * optional. `SettingsService` enforces that on every save, through `refusal`.
 */
@NamespaceAccessible
public with sharing class OrganizationAddress {
	private static final String STREET = 'Organization_Street__c';
	private static final String STREET_2 = 'Organization_Street_2__c';
	private static final String CITY = 'Organization_City__c';
	private static final String STATE = 'Organization_State__c';
	private static final String POSTAL_CODE = 'Organization_Postal_Code__c';
	private static final String COUNTRY = 'Organization_Country__c';

	/** The six parts' Core setting keys, in the order they are printed, for the code that saves them. */
	public static List<String> partKeys() {
		return new List<String>{ STREET, STREET_2, CITY, STATE, POSTAL_CODE, COUNTRY };
	}

	/** Each part's label, by key, as the Organization Address page shows it. */
	public static Map<String, String> partLabels() {
		return new Map<String, String>{
			STREET => System.Label.Core_OrganizationAddress_Street,
			STREET_2 => System.Label.Core_OrganizationAddress_Street2,
			CITY => System.Label.Core_OrganizationAddress_City,
			STATE => System.Label.Core_OrganizationAddress_State,
			POSTAL_CODE => System.Label.Core_OrganizationAddress_PostalCode,
			COUNTRY => System.Label.Core_OrganizationAddress_Country
		};
	}

	/** The saved address as printable lines: blanks skipped, `City, State Zip` on one line. */
	@NamespaceAccessible
	public static List<String> lines() {
		return lines(savedValues());
	}

	/** The saved address on one line, the lines joined with commas. Empty when none is saved. */
	@NamespaceAccessible
	public static String oneLine() {
		return oneLine(savedValues());
	}

	/** An address, its parts keyed as `partKeys` names them, as printable lines. */
	public static List<String> lines(Map<String, String> parts) {
		List<String> printable = new List<String>();
		if (parts == null) {
			return printable;
		}
		addIfPresent(printable, parts.get(STREET));
		addIfPresent(printable, parts.get(STREET_2));
		addIfPresent(printable, localityLine(parts));
		addIfPresent(printable, parts.get(COUNTRY));
		return printable;
	}

	public static String oneLine(Map<String, String> parts) {
		return String.join(lines(parts), ', ');
	}

	/**
	 * The saved parts keyed by their setting key, for the screens that edit them. A part that is
	 * not saved is an empty string, so a screen never has to tell null from blank.
	 */
	public static Map<String, String> savedParts() {
		Map<String, String> result = new Map<String, String>();
		for (String part : partKeys()) {
			String text = SettingsService.coreText(part);
			result.put(part, text == null ? '' : text);
		}
		return result;
	}

	/**
	 * The message that refuses this address, its parts keyed as `partKeys` names them, or null
	 * when it may be saved: blank, or filled in with street, city, state and postal code all
	 * present. The message names what is missing.
	 */
	public static String refusal(Map<String, String> candidate) {
		Boolean anyFilled = false;
		for (String part : partKeys()) {
			anyFilled = anyFilled || isFilled(candidate.get(part));
		}
		if (!anyFilled) {
			return null;
		}
		List<String> missing = new List<String>();
		addIfBlank(missing, candidate.get(STREET), System.Label.Core_OrganizationAddress_Street);
		addIfBlank(missing, candidate.get(CITY), System.Label.Core_OrganizationAddress_City);
		addIfBlank(missing, candidate.get(STATE), System.Label.Core_OrganizationAddress_State);
		addIfBlank(missing, candidate.get(POSTAL_CODE), System.Label.Core_OrganizationAddress_PostalCode);
		if (missing.isEmpty()) {
			return null;
		}
		return String.format(
			BarnHelp.text('Core', 'Core_OrganizationAddress_IncompleteError'),
			new List<Object>{ String.join(missing, ', ') }
		);
	}

	/** The saved parts, keyed as `partKeys` names them; a part not saved is null. */
	private static Map<String, String> savedValues() {
		Map<String, String> result = new Map<String, String>();
		for (String part : partKeys()) {
			result.put(part, SettingsService.coreText(part));
		}
		return result;
	}

	private static String localityLine(Map<String, String> parts) {
		String line = clean(parts.get(CITY));
		String state = clean(parts.get(STATE));
		String postal = clean(parts.get(POSTAL_CODE));
		if (state != '') {
			line = line == '' ? state : line + ', ' + state;
		}
		if (postal != '') {
			line = line == '' ? postal : line + ' ' + postal;
		}
		return line;
	}

	private static String clean(String text) {
		return text == null ? '' : text.trim();
	}

	private static Boolean isFilled(String text) {
		return String.isNotBlank(text);
	}

	private static void addIfPresent(List<String> target, String text) {
		if (isFilled(text)) {
			target.add(text.trim());
		}
	}

	private static void addIfBlank(List<String> target, String text, String name) {
		if (!isFilled(text)) {
			target.add(name);
		}
	}
}

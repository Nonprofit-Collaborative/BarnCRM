/**
 * Which standard Salesforce access a person still lacks for the BarnCRM roles and permission
 * sets they hold. A packaged permission set cannot carry access to accounts, contacts or
 * Salesforce's own permissions, so that part comes from the org's profiles and permission sets,
 * and somebody given only a BarnCRM role meets "Access to entity 'Contact' denied".
 *
 * The needs are `StandardAccessNeeds`. What the person has is read from every permission set
 * assigned to them: their profile owns one, and a permission set group has one that holds what
 * the group gives after muting. Read only, and always the same four queries. As the running
 * user, who needs Salesforce's View Setup to read other people's access.
 */
public with sharing class StandardAccessCheck {
	/** The access letters of `StandardAccessNeeds`, in Setup's order, by ObjectPermissions field. */
	private static final Map<String, String> OBJECT_ACCESS = new Map<String, String>{
		'R' => 'PermissionsRead',
		'C' => 'PermissionsCreate',
		'E' => 'PermissionsEdit',
		'D' => 'PermissionsDelete',
		'V' => 'PermissionsViewAllRecords',
		'M' => 'PermissionsModifyAllRecords'
	};
	private static final String VIEW_ALL_DATA = 'PermissionsViewAllData';
	private static final String MODIFY_ALL_DATA = 'PermissionsModifyAllData';
	private static final Map<String, Schema.SObjectField> PERMISSION_SET_FIELDS = Schema.SObjectType.PermissionSet.fields.getMap();
	private static Set<String> permissionFields;

	/** The needs by permission set; a test puts its own in, set before the first check. */
	@TestVisible
	private static Map<String, List<String>> needs = StandardAccessNeeds.GRANTS;

	/** What the check found about one person. */
	public class Result {
		public String userName;
		/** One plain line per kind of access that is missing; empty when nothing is. */
		public List<String> missing = new List<String>();
	}

	/** Needed or held access: letters by object, letters by `Object.Field`, and permission fields. */
	private class Access {
		private final Map<String, Set<String>> objects = new Map<String, Set<String>>();
		private final Map<String, Set<String>> fields = new Map<String, Set<String>>();
		private final Set<String> permissions = new Set<String>();

		private void add(String entry) {
			List<String> parts = entry.split(':');
			if (parts[0] == 'user') {
				permissions.add('Permissions' + parts[1]);
			} else {
				addTo(parts[0] == 'object' ? objects : fields, parts[1], parts[2].split(''));
			}
		}
	}

	/**
	 * Checks one person.
	 *
	 * @param userId the person
	 * @return their name and what they lack
	 */
	public static Result forUser(Id userId) {
		List<PermissionSetAssignment> assignments = assignmentsOf(userId);
		Result result = new Result();
		Access held = new Access();
		Set<Id> setIds = new Set<Id>();
		Set<Id> groupIds = new Set<Id>();
		Set<String> barnSets = new Set<String>();
		Boolean sawProfile = false;
		for (PermissionSetAssignment assignment : assignments) {
			result.userName = assignment.Assignee.Name;
			setIds.add(assignment.PermissionSetId);
			if (assignment.PermissionSetGroupId != null) {
				groupIds.add(assignment.PermissionSetGroupId);
			}
			PermissionSet assigned = assignment.PermissionSet;
			sawProfile = sawProfile || assigned.IsOwnedByProfile;
			addIfOurs(barnSets, assigned);
			for (String permission : permissionFields()) {
				if (assigned.get(permission) == true) {
					held.permissions.add(permission);
				}
			}
		}
		if (!sawProfile) {
			// Every person has a profile, so the running user is not being shown all of it, and a
			// list of what is missing would be wrong.
			throw new AccessService.AccessException(BarnHelp.text('Core', 'Core_Access_StandardUnreadable'));
		}
		for (PermissionSetGroupComponent component : [
			SELECT PermissionSet.Name, PermissionSet.NamespacePrefix
			FROM PermissionSetGroupComponent
			WHERE PermissionSetGroupId IN :groupIds
			WITH USER_MODE
		]) {
			if (component.PermissionSet != null) {
				addIfOurs(barnSets, component.PermissionSet);
			}
		}

		Access needed = neededBy(barnSets);
		readObjectAccess(setIds, needed, held);
		readFieldAccess(setIds, needed, held);
		result.missing = missingLines(needed, held);
		return result;
	}

	/** Dynamic, because which user permissions a permission set can hold depends on the org. */
	private static List<PermissionSetAssignment> assignmentsOf(Id userId) {
		String soql =
			'SELECT Assignee.Name, PermissionSetId, PermissionSetGroupId, PermissionSet.Name,' +
			' PermissionSet.NamespacePrefix, PermissionSet.IsOwnedByProfile';
		for (String permission : permissionFields()) {
			soql += ', PermissionSet.' + permission;
		}
		return (List<PermissionSetAssignment>) Database.queryWithBinds(
			soql + ' FROM PermissionSetAssignment WHERE AssigneeId = :userId',
			new Map<String, Object>{ 'userId' => userId },
			AccessLevel.USER_MODE
		);
	}

	/** Every user permission the needs name that a permission set in this org can hold. */
	private static Set<String> permissionFields() {
		if (permissionFields == null) {
			Access all = neededBy(needs.keySet());
			all.permissions.addAll(new Set<String>{ VIEW_ALL_DATA, MODIFY_ALL_DATA });
			permissionFields = new Set<String>();
			for (String permission : all.permissions) {
				if (PERMISSION_SET_FIELDS.containsKey(permission.toLowerCase())) {
					permissionFields.add(permission);
				}
			}
		}
		return permissionFields;
	}

	private static void addIfOurs(Set<String> names, PermissionSet candidate) {
		if (candidate.NamespacePrefix == NamespaceUtil.namespacePrefix()) {
			names.add(candidate.Name);
		}
	}

	private static Access neededBy(Set<String> permissionSetNames) {
		Access needed = new Access();
		// In the table's order, so the same needs always read the same way.
		for (String name : needs.keySet()) {
			if (permissionSetNames.contains(name)) {
				for (String entry : needs.get(name)) {
					needed.add(entry);
				}
			}
		}
		return needed;
	}

	private static void readObjectAccess(Set<Id> setIds, Access needed, Access held) {
		Set<String> objectNames = needed.objects.keySet();
		for (ObjectPermissions grant : [
			SELECT
				SobjectType,
				PermissionsRead,
				PermissionsCreate,
				PermissionsEdit,
				PermissionsDelete,
				PermissionsViewAllRecords,
				PermissionsModifyAllRecords
			FROM ObjectPermissions
			WHERE ParentId IN :setIds AND SobjectType IN :objectNames
			WITH USER_MODE
		]) {
			for (String letter : OBJECT_ACCESS.keySet()) {
				if (grant.get(OBJECT_ACCESS.get(letter)) == true) {
					addTo(held.objects, grant.SobjectType, new List<String>{ letter });
				}
			}
		}
		// These two reach every object, whatever the object's own rows say.
		List<String> everywhere = new List<String>();
		if (held.permissions.contains(MODIFY_ALL_DATA)) {
			everywhere.addAll(OBJECT_ACCESS.keySet());
		} else if (held.permissions.contains(VIEW_ALL_DATA)) {
			everywhere.addAll(new List<String>{ 'R', 'V' });
		}
		for (String objectName : objectNames) {
			addTo(held.objects, objectName, everywhere);
		}
	}

	private static void readFieldAccess(Set<Id> setIds, Access needed, Access held) {
		Map<String, String> neededByGranted = new Map<String, String>();
		for (String field : needed.fields.keySet()) {
			neededByGranted.put(field, field);
			// An address is granted as a whole; an org may list the grant under its street instead.
			if (field.endsWith('Address')) {
				neededByGranted.put(field.removeEnd('Address') + 'Street', field);
			}
		}
		Set<String> granted = neededByGranted.keySet();
		for (FieldPermissions grant : [
			SELECT Field, PermissionsRead, PermissionsEdit
			FROM FieldPermissions
			WHERE ParentId IN :setIds AND Field IN :granted
			WITH USER_MODE
		]) {
			List<String> letters = new List<String>();
			if (grant.PermissionsRead) {
				letters.add('R');
			}
			if (grant.PermissionsEdit) {
				letters.add('E');
			}
			addTo(held.fields, neededByGranted.get(grant.Field), letters);
		}
	}

	private static List<String> missingLines(Access needed, Access held) {
		List<String> lines = new List<String>();
		for (String objectName : needed.objects.keySet()) {
			Schema.SObjectType objectType = NamespaceUtil.objectType(objectName);
			List<String> lacking = lacking(needed.objects.get(objectName), held.objects.get(objectName));
			if (objectType != null && !lacking.isEmpty()) {
				lines.add(objectType.getDescribe().getLabelPlural() + ': ' + namesOf(lacking));
			}
		}
		lines.addAll(missingFieldLines(needed, held));

		List<String> permissions = new List<String>();
		for (String permission : needed.permissions) {
			if (permissionFields().contains(permission) && !held.permissions.contains(permission)) {
				permissions.add(PERMISSION_SET_FIELDS.get(permission.toLowerCase()).getDescribe().getLabel());
			}
		}
		if (!permissions.isEmpty()) {
			lines.add(
				BarnHelp.text('Core', 'Core_Access_StandardUserPermissions') + ': ' + String.join(permissions, ', ')
			);
		}
		return lines;
	}

	/** One line per object and access: "Contact fields (Read, Edit): Account Name, Email". */
	private static List<String> missingFieldLines(Access needed, Access held) {
		Map<String, List<String>> fieldsByStart = new Map<String, List<String>>();
		for (String field : needed.fields.keySet()) {
			List<String> lacking = lacking(needed.fields.get(field), held.fields.get(field));
			Schema.SObjectType objectType = NamespaceUtil.objectType(field.substringBefore('.'));
			String label = objectType == null ? null : labelOf(objectType, field.substringAfter('.'));
			if (label == null || lacking.isEmpty()) {
				continue;
			}
			String start = BarnHelp.text(
				'Core',
				'Core_Access_StandardFields',
				new List<Object>{ objectType.getDescribe().getLabel(), namesOf(lacking) }
			);
			if (!fieldsByStart.containsKey(start)) {
				fieldsByStart.put(start, new List<String>());
			}
			fieldsByStart.get(start).add(label);
		}
		List<String> lines = new List<String>();
		for (String start : fieldsByStart.keySet()) {
			lines.add(start + ': ' + String.join(fieldsByStart.get(start), ', '));
		}
		return lines;
	}

	/** The field's name as Setup shows it, or null for a field this org does not let anyone grant. */
	private static String labelOf(Schema.SObjectType objectType, String fieldName) {
		Schema.SObjectField field = NamespaceUtil.field(objectType, fieldName);
		if (field == null) {
			return null;
		}
		Schema.DescribeFieldResult described = field.getDescribe();
		if (!described.isPermissionable() && described.getType() != Schema.DisplayType.ADDRESS) {
			return null;
		}
		// Salesforce labels the lookup "Account ID"; Setup lists it by the name people see.
		return fieldName == 'AccountId'
			? BarnHelp.text('Core', 'Core_Access_StandardAccountName')
			: described.getLabel();
	}

	private static List<String> lacking(Set<String> needed, Set<String> held) {
		List<String> letters = new List<String>();
		for (String letter : OBJECT_ACCESS.keySet()) {
			if (needed.contains(letter) && (held == null || !held.contains(letter))) {
				letters.add(letter);
			}
		}
		return letters;
	}

	private static String namesOf(List<String> letters) {
		Map<String, String> names = new Map<String, String>{
			'R' => BarnHelp.text('Core', 'Core_Access_StandardRead'),
			'C' => BarnHelp.text('Core', 'Core_Access_StandardCreate'),
			'E' => BarnHelp.text('Core', 'Core_Access_StandardEdit'),
			'D' => BarnHelp.text('Core', 'Core_Access_StandardDelete'),
			'V' => BarnHelp.text('Core', 'Core_Access_StandardViewAll'),
			'M' => BarnHelp.text('Core', 'Core_Access_StandardModifyAll')
		};
		List<String> words = new List<String>();
		for (String letter : letters) {
			words.add(names.get(letter));
		}
		return String.join(words, ', ');
	}

	private static void addTo(Map<String, Set<String>> lettersByName, String name, List<String> letters) {
		if (!lettersByName.containsKey(name)) {
			lettersByName.put(name, new Set<String>());
		}
		lettersByName.get(name).addAll(letters);
	}
}

import ORGANIZATION from '@salesforce/label/c.Core_Settings_NavGroup_Organization';
import PEOPLE from '@salesforce/label/c.Core_SettingsGroup_People';
import DATA from '@salesforce/label/c.Core_Settings_NavGroup_Data';
import FUNDRAISING from '@salesforce/label/c.Core_Settings_NavGroup_Fundraising';
import PROGRAMS from '@salesforce/label/c.Core_Settings_NavGroup_Programs';
import ACTIVITIES from '@salesforce/label/c.Core_Settings_NavGroup_Activities';
import MORE from '@salesforce/label/c.Core_Settings_NavGroup_More';
import SYSTEM from '@salesforce/label/c.Core_Settings_NavGroup_System';

/**
 * The navigation groups, by the value a Setting Definition row gives in Group, in the order
 * they show. Each section's rows say which group it is in, its icon and its place in the group;
 * the server sends the sections in that order. A section whose rows name no group goes in More,
 * which sits before System so Error Log is always the last item.
 */
const GROUPS = [
  { name: 'organization', label: ORGANIZATION },
  { name: 'people', label: PEOPLE },
  { name: 'data', label: DATA },
  { name: 'fundraising', label: FUNDRAISING },
  { name: 'programs', label: PROGRAMS },
  { name: 'activities', label: ACTIVITIES },
  { name: 'more', label: MORE },
  { name: 'system', label: SYSTEM }
];

const OTHER_ICON = 'utility:settings';

/**
 * Where a row's Open button goes: a target that is an object (Form__c) opens that object's tab,
 * where its records are set up; any other target is a page tab.
 */
export function openPageReference(target) {
  return String(target).endsWith('__c')
    ? { type: 'standard__objectPage', attributes: { objectApiName: target, actionName: 'home' } }
    : { type: 'standard__navItemPage', attributes: { apiName: target } };
}

/**
 * The groups to show for these sections (`{ name, navigationGroup, iconName }`, in the order
 * the server sends them): `{ name, label, items: [{ name, label, iconName }] }`. A group with
 * no section in this org is left out.
 */
export function navigationGroups(sections) {
  const groups = GROUPS.map((group) => ({ name: group.name, label: group.label, items: [] }));
  const more = groups.find((group) => group.name === 'more');
  sections.forEach((section) => {
    const wanted = String(section.navigationGroup || '').toLowerCase();
    const group = groups.find((candidate) => candidate.name === wanted) || more;
    group.items.push({
      name: section.name,
      label: section.name,
      iconName: section.iconName || OTHER_ICON
    });
  });
  return groups.filter((group) => group.items.length > 0);
}

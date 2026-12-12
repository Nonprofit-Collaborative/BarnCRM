import { parseShownWhen, heldValue, hiddenKeys, rowId, dependsOn } from '../settingsShownWhen';

const row = (name, extra = {}) => ({
  key: `${name}__c`,
  name,
  dataType: 'Text',
  value: null,
  checked: false,
  ...extra
});
const page = (...settings) => [{ name: 'Page', settings }];

describe('settingsShownWhen', () => {
  it('knows a row by its DeveloperName, and by its key only when it has none', () => {
    expect(rowId(row('Box'))).toBe('Box');
    expect(rowId({ key: 'Only_Key__c' })).toBe('Only_Key__c');
    expect(rowId(undefined)).toBe('');
  });

  it('reads one condition, several, and none', () => {
    expect(parseShownWhen('Reminders_Enabled=true')).toEqual([
      { name: 'Reminders_Enabled', value: 'true' }
    ]);
    expect(parseShownWhen(' Tasks=true | Emails=true ')).toEqual([
      { name: 'Tasks', value: 'true' },
      { name: 'Emails', value: 'true' }
    ]);
    expect(parseShownWhen('')).toEqual([]);
    expect(parseShownWhen(null)).toEqual([]);
  });

  it('holds a checkbox as true or false and anything else as its text, edits first', () => {
    const box = row('Box', { dataType: 'Checkbox', checked: true });
    expect(heldValue(box, {})).toBe('true');
    expect(heldValue(box, { Box: false })).toBe('false');
    const choice = row('Choice', { dataType: 'Picklist', value: 'Daily' });
    expect(heldValue(choice, {})).toBe('Daily');
    expect(heldValue(choice, { Choice: 'Weekly' })).toBe('Weekly');
    expect(heldValue(row('Blank'), {})).toBe('');
  });

  it('shows a row while any one of its conditions is met', () => {
    const sections = page(
      row('Tasks', { dataType: 'Checkbox', checked: false }),
      row('Emails', { dataType: 'Checkbox', checked: true }),
      row('Lead_Days', { shownWhen: 'Tasks=true|Emails=true' })
    );
    expect(hiddenKeys(sections, {}, []).has('Lead_Days')).toBe(false);
    expect(hiddenKeys(sections, { Emails: false }, []).has('Lead_Days')).toBe(true);
  });

  it('matches a picklist value', () => {
    const sections = page(
      row('Frequency', { dataType: 'Picklist', value: 'Daily' }),
      row('Summary', { shownWhen: 'Frequency=Weekly' })
    );
    expect(hiddenKeys(sections, {}, []).has('Summary')).toBe(true);
    expect(hiddenKeys(sections, { Frequency: 'Weekly' }, []).has('Summary')).toBe(false);
  });

  it('hides a row while the row it depends on is hidden, down a chain', () => {
    const sections = page(
      row('A', { dataType: 'Checkbox', checked: false }),
      row('B', { dataType: 'Checkbox', checked: true, shownWhen: 'A=true' }),
      row('C', { shownWhen: 'B=true' })
    );
    const hidden = hiddenKeys(sections, {}, []);
    expect(hidden.has('B')).toBe(true);
    expect(hidden.has('C')).toBe(true);
    expect(hidden.has('A')).toBe(false);
  });

  it('ignores a row that is not installed and hides for one that is installed but off the page', () => {
    const sections = page(
      row('Ignored', { shownWhen: 'Not_Installed=true' }),
      row('Hidden', { shownWhen: 'Off_Page=true' })
    );
    const hidden = hiddenKeys(sections, {}, ['Off_Page']);
    expect(hidden.has('Ignored')).toBe(false);
    expect(hidden.has('Hidden')).toBe(true);
  });

  it('reads a controller in another section', () => {
    const sections = [
      {
        name: 'Payments',
        settings: [row('Payments_Enabled', { dataType: 'Checkbox', checked: true })]
      },
      { name: 'Events', settings: [row('Online', { shownWhen: 'Payments_Enabled=true' })] }
    ];
    expect(hiddenKeys(sections, {}, []).size).toBe(0);
    expect(hiddenKeys(sections, { Payments_Enabled: false }, []).has('Online')).toBe(true);
  });

  it('keeps two modules whose rows share a settings field apart', () => {
    // Governance Hub's reminder switch shows only while the hub is on; Events' own switch, on
    // the same field name in its own settings group, always shows.
    const sections = [
      {
        name: 'Governance Hub',
        settings: [
          row('Governance_Hub_Enabled', { dataType: 'Checkbox', checked: false }),
          row('CorporateHub_Reminders_Enabled', {
            key: 'Reminders_Enabled__c',
            dataType: 'Checkbox',
            checked: false,
            shownWhen: 'Governance_Hub_Enabled=true'
          })
        ]
      },
      {
        name: 'Events',
        settings: [
          row('Events_Reminders_Enabled', {
            key: 'Reminders_Enabled__c',
            dataType: 'Checkbox',
            checked: true
          }),
          row('Events_Reminder_Lead_Days', { shownWhen: 'Events_Reminders_Enabled=true' })
        ]
      }
    ];
    expect([...hiddenKeys(sections, {}, [])]).toEqual(['CorporateHub_Reminders_Enabled']);
    // An edit to the hub's own switch leaves the Events rows alone.
    const edited = hiddenKeys(
      sections,
      { Governance_Hub_Enabled: true, CorporateHub_Reminders_Enabled: false },
      []
    );
    expect(edited.size).toBe(0);
    const eventsOff = hiddenKeys(sections, { Events_Reminders_Enabled: false }, []);
    expect(eventsOff.has('Events_Reminder_Lead_Days')).toBe(true);
    expect(eventsOff.has('Events_Reminders_Enabled')).toBe(false);
  });

  it('never loops on rows that name each other, and answers the same in any order', () => {
    const first = row('X', { shownWhen: 'Y=a' });
    const second = row('Y', { value: 'b', shownWhen: 'X=' });
    expect(() => hiddenKeys(page(first, second), {}, [])).not.toThrow();
    expect([...hiddenKeys(page(first, second), {}, [])].sort()).toEqual(
      [...hiddenKeys(page(second, first), {}, [])].sort()
    );
  });

  it('names what a row waits on, with the choice label of a picklist', () => {
    const sections = page(
      row('Switch', { label: 'Send reminders', dataType: 'Checkbox' }),
      row('Frequency', {
        label: 'How often',
        dataType: 'Picklist',
        options: [{ value: 'Weekly', label: 'Every week' }]
      }),
      row('Both', { shownWhen: 'Switch=true|Frequency=Weekly|Not_Installed=true' })
    );
    expect(dependsOn(sections[0].settings[2], sections)).toEqual([
      { label: 'Send reminders', isCheckbox: true, valueLabel: 'true' },
      { label: 'How often', isCheckbox: false, valueLabel: 'Every week' }
    ]);
    expect(dependsOn(sections[0].settings[0], sections)).toEqual([]);
  });
});

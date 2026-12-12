import { parseShownWhen, heldValue, hiddenKeys } from '../settingsShownWhen';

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
    expect(heldValue(box, { Box__c: false })).toBe('false');
    const choice = row('Choice', { dataType: 'Picklist', value: 'Daily' });
    expect(heldValue(choice, {})).toBe('Daily');
    expect(heldValue(choice, { Choice__c: 'Weekly' })).toBe('Weekly');
    expect(heldValue(row('Blank'), {})).toBe('');
  });

  it('shows a row while any one of its conditions is met', () => {
    const sections = page(
      row('Tasks', { dataType: 'Checkbox', checked: false }),
      row('Emails', { dataType: 'Checkbox', checked: true }),
      row('Lead_Days', { shownWhen: 'Tasks=true|Emails=true' })
    );
    expect(hiddenKeys(sections, {}, []).has('Lead_Days__c')).toBe(false);
    expect(hiddenKeys(sections, { Emails__c: false }, []).has('Lead_Days__c')).toBe(true);
  });

  it('matches a picklist value', () => {
    const sections = page(
      row('Frequency', { dataType: 'Picklist', value: 'Daily' }),
      row('Summary', { shownWhen: 'Frequency=Weekly' })
    );
    expect(hiddenKeys(sections, {}, []).has('Summary__c')).toBe(true);
    expect(hiddenKeys(sections, { Frequency__c: 'Weekly' }, []).has('Summary__c')).toBe(false);
  });

  it('hides a row while the row it depends on is hidden, down a chain', () => {
    const sections = page(
      row('A', { dataType: 'Checkbox', checked: false }),
      row('B', { dataType: 'Checkbox', checked: true, shownWhen: 'A=true' }),
      row('C', { shownWhen: 'B=true' })
    );
    const hidden = hiddenKeys(sections, {}, []);
    expect(hidden.has('B__c')).toBe(true);
    expect(hidden.has('C__c')).toBe(true);
    expect(hidden.has('A__c')).toBe(false);
  });

  it('ignores a row that is not installed and hides for one that is installed but off the page', () => {
    const sections = page(
      row('Ignored', { shownWhen: 'Not_Installed=true' }),
      row('Hidden', { shownWhen: 'Off_Page=true' })
    );
    const hidden = hiddenKeys(sections, {}, ['Off_Page']);
    expect(hidden.has('Ignored__c')).toBe(false);
    expect(hidden.has('Hidden__c')).toBe(true);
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
    expect(hiddenKeys(sections, { Payments_Enabled__c: false }, []).has('Online__c')).toBe(true);
  });

  it('never loops on rows that name each other', () => {
    const sections = page(
      row('X', { shownWhen: 'Y=a' }),
      row('Y', { value: 'a', shownWhen: 'X=' })
    );
    expect(() => hiddenKeys(sections, {}, [])).not.toThrow();
  });
});

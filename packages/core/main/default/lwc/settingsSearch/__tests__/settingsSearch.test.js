import { createElement } from 'lwc';
import SettingsSearch from 'c/settingsSearch';
import { matchSettings } from '../settingsMatch';
import { expectAccessible } from 'barn/a11y';

const ROWS = [
  {
    id: 'Formal_Greeting_Pattern',
    key: 'Formal_Greeting_Pattern__c',
    label: 'Formal greeting pattern',
    section: 'Households',
    hidden: false
  },
  {
    id: 'Informal_Greeting_Pattern',
    key: 'Informal_Greeting_Pattern__c',
    label: 'Informal greeting',
    section: 'Households',
    hidden: false
  },
  {
    id: 'Events_Reminder_Lead_Days',
    key: 'Reminder_Lead_Days__c',
    label: 'Days before an event to remind',
    helpLine: 'Attendees get the reminder this many days before.',
    section: 'Events',
    box: 'Reminders',
    hidden: true,
    waitsOn: 'Shows when Send event reminders is on'
  }
];

function build(rows = ROWS) {
  const element = createElement('c-settings-search', { is: SettingsSearch });
  element.rows = rows;
  document.body.appendChild(element);
  return element;
}

async function type(element, term) {
  const input = element.shadowRoot.querySelector('lightning-input');
  input.value = term;
  input.dispatchEvent(new CustomEvent('change'));
  await Promise.resolve();
}

const links = (element) =>
  Array.from(element.shadowRoot.querySelectorAll('button')).map((button) => button.dataset.key);

describe('settingsMatch', () => {
  it('matches the name, help line, description, page, box and field, in any case', () => {
    expect(matchSettings(ROWS, 'GREETING').map((row) => row.id)).toEqual([
      'Formal_Greeting_Pattern',
      'Informal_Greeting_Pattern'
    ]);
    expect(matchSettings(ROWS, 'many days').map((row) => row.id)).toEqual([
      'Events_Reminder_Lead_Days'
    ]);
    expect(matchSettings(ROWS, 'households')).toHaveLength(2);
    expect(matchSettings(ROWS, 'reminders')).toHaveLength(1);
    expect(matchSettings(ROWS, 'lead_days__c')).toHaveLength(1);
    expect(matchSettings(ROWS, '   ')).toEqual([]);
    expect(matchSettings(undefined, 'x')).toEqual([]);
  });
});

describe('c-settings-search', () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
  });

  it('searches the rows the console holds as Maria types, with no server call', async () => {
    const element = build();
    await type(element, 'greeting');
    expect(links(element)).toEqual(['Formal_Greeting_Pattern', 'Informal_Greeting_Pattern']);
  });

  it('tells the console which section to open and which row, by its id', async () => {
    const element = build();
    const handler = jest.fn();
    element.addEventListener('settingselect', handler);
    await type(element, 'greeting');

    element.shadowRoot.querySelector('button').click();

    expect(handler).toHaveBeenCalled();
    expect(handler.mock.calls[0][0].detail).toEqual({
      section: 'Households',
      key: 'Formal_Greeting_Pattern'
    });
  });

  it('leaves out a row the console hides now, and lists it again once it shows', async () => {
    const element = build([ROWS[0], { ...ROWS[1], hidden: true }]);
    await type(element, 'greeting');
    expect(links(element)).toEqual(['Formal_Greeting_Pattern']);

    element.rows = ROWS.slice(0, 2);
    await Promise.resolve();
    expect(links(element)).toEqual(['Formal_Greeting_Pattern', 'Informal_Greeting_Pattern']);
  });

  it('says a hidden setting matches and names what it waits on, rather than "no settings match"', async () => {
    const element = build();
    await type(element, 'remind');

    expect(links(element)).toEqual([]);
    expect(element.shadowRoot.querySelector('[data-id="only-hidden"]')).not.toBeNull();
    const waitsOn = element.shadowRoot.querySelector('[data-waits-on="Events_Reminder_Lead_Days"]');
    expect(waitsOn.textContent).toBe('Shows when Send event reminders is on');
    expect(element.shadowRoot.querySelector('p.slds-text-color_weak[role="status"]')).toBeNull();
  });

  it('says so plainly when nothing matches', async () => {
    const element = build();
    await type(element, 'zzz');
    expect(element.shadowRoot.querySelector('p[role="status"]')).not.toBeNull();
    expect(element.shadowRoot.querySelector('[data-id="only-hidden"]')).toBeNull();
  });

  it('clears the results when the box is emptied, and lists nothing for blanks', async () => {
    const element = build();
    await type(element, 'greeting');
    await type(element, '   ');
    expect(element.shadowRoot.querySelectorAll('li')).toHaveLength(0);
    expect(element.shadowRoot.querySelector('p[role="status"]')).toBeNull();
  });

  it('is accessible, with results and with only hidden ones', async () => {
    const element = build();
    await type(element, 'greeting');
    await expectAccessible(element);
    await type(element, 'remind');
    await expectAccessible(element);
  });
});

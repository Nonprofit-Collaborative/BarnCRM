import { createElement } from 'lwc';
import SettingsConsole from 'c/settingsConsole';
import getConsoleModel from '@salesforce/apex/SettingsController.getConsoleModel';
import getRecentChanges from '@salesforce/apex/SettingsController.getRecentChanges';
import * as navigation from 'lightning/navigation';
import { groupRows, findBox, boxOf, LIMITS_BOX } from '../settingsGroups';

// The boxed sub-sections on every BarnCRM Settings page. Each row names its box (Box on its
// Setting Definition row); Limits and Retention is last and closed until opened.

jest.mock('@salesforce/apex/SettingsController.getConsoleModel', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/SettingsController.saveSettings', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/SettingsController.getRecentChanges', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/SettingsController.search', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock(
  '@salesforce/apex/SettingsController.getSetupChecks',
  () => ({ default: jest.fn().mockResolvedValue({}) }),
  { virtual: true }
);

const PAGE = 'People and Households';

function row(key, label, box, section = PAGE, dataType = 'Checkbox') {
  return {
    key,
    label,
    description: null,
    dataType,
    section,
    box,
    component: null,
    navigationTarget: dataType === 'Component' ? 'Org_Optimizer' : null,
    helpUrl: null,
    value: 'false',
    checked: false,
    options: []
  };
}

/** People and Households in four boxes, a General page with a limits box, and one with none. */
function consoleModel() {
  return {
    canEdit: true,
    sections: [
      {
        name: PAGE,
        settings: [
          row('Household_Membership_Mode__c', 'How people belong to a household', 'People'),
          row('Auto_Create_Households__c', 'Create a household automatically', 'People'),
          row('Delete_Empty_Households__c', 'Delete a household once it is empty', 'Households'),
          row(
            'Keep_Households_Of_Deleted_People__c',
            'Keep the households of deleted people',
            'Households'
          ),
          row(
            'Household_Naming_Preview',
            'Preview and Recompute',
            'Household Names and Greetings',
            PAGE,
            'Component'
          ),
          row(
            'Include_Deceased_In_Name__c',
            'Include people who have died in names',
            'Household Names and Greetings'
          ),
          row(
            'Relationship_Auto_Reciprocal__c',
            'Keep both sides of relationships in step',
            'Relationships'
          )
        ]
      },
      {
        name: 'General',
        settings: [
          row('Import_Chunk_Size__c', 'Rows per import batch', LIMITS_BOX, 'General'),
          row('Coexistence_Mode__c', 'Coexistence mode', 'Preferences', 'General'),
          row('Not_Yet_Boxed__c', 'A new General setting', null, 'General')
        ]
      },
      {
        name: 'Duplicate Manager',
        settings: [
          row('Duplicate_Review', 'Duplicate Manager', null, 'Duplicate Manager', 'Component')
        ]
      }
    ]
  };
}

function build() {
  const element = createElement('c-settings-console', { is: SettingsConsole });
  document.body.appendChild(element);
  return element;
}

function settle() {
  // eslint-disable-next-line @lwc/lwc/no-async-operation
  return new Promise((resolve) => setTimeout(resolve, 0));
}

function boxes(element) {
  return Array.from(element.shadowRoot.querySelectorAll('section.slds-box')).map((box) => ({
    id: box.dataset.box,
    heading: box.querySelector('h2').textContent.trim(),
    keys: Array.from(box.querySelectorAll('div[role="group"]')).map(
      (group) => group.querySelector('[data-key]').dataset.key
    )
  }));
}

function openSection(name) {
  navigation.CurrentPageReference.emit({ state: { c__section: name } });
}

describe('c-settings-console boxed sub-sections', () => {
  beforeEach(() => {
    getConsoleModel.mockResolvedValue(consoleModel());
    getRecentChanges.mockResolvedValue([]);
  });

  afterEach(() => {
    jest.clearAllMocks();
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
  });

  it('shows each row in the box it names, in the order of the rows', async () => {
    const element = build();
    await settle();

    const shown = boxes(element);
    expect(shown.map((box) => box.heading)).toEqual([
      'People',
      'Households',
      'Household Names and Greetings',
      'Relationships'
    ]);
    expect(shown[0].keys).toEqual(['Household_Membership_Mode__c', 'Auto_Create_Households__c']);
    expect(shown[2].keys).toEqual(['Household_Naming_Preview', 'Include_Deceased_In_Name__c']);
    expect(shown[3].keys).toEqual(['Relationship_Auto_Reciprocal__c']);
    const box = element.shadowRoot.querySelector('section.slds-box');
    expect(box.getAttribute('aria-labelledby')).toBe(box.querySelector('h2').id);
  });

  it('puts a row that names no box in the box titled with its page, so no setting disappears', async () => {
    const element = build();
    await settle();
    openSection('General');
    await settle();

    const shown = boxes(element);
    expect(shown.map((box) => box.id)).toEqual(['Preferences', 'General', LIMITS_BOX]);
    expect(shown[1].keys).toEqual(['Not_Yet_Boxed__c']);
  });

  it('keeps Limits and Retention last and closed until its heading is clicked', async () => {
    const element = build();
    await settle();
    openSection('General');
    await settle();

    const limits = () => element.shadowRoot.querySelector(`section[data-box="${LIMITS_BOX}"]`);
    const toggle = limits().querySelector('button[data-box-toggle]');
    expect(toggle.getAttribute('aria-expanded')).toBe('false');
    expect(limits().querySelector('[data-key="Import_Chunk_Size__c"]')).toBeNull();

    toggle.click();
    await settle();
    expect(limits().querySelector('button[data-box-toggle]').getAttribute('aria-expanded')).toBe(
      'true'
    );
    expect(limits().querySelector('[data-key="Import_Chunk_Size__c"]')).not.toBeNull();
    // An ordinary box has no toggle.
    const preferences = element.shadowRoot.querySelector('section[data-box="Preferences"]');
    expect(preferences.querySelector('button[data-box-toggle]')).toBeNull();
  });

  it('opens Limits and Retention when a link names it', async () => {
    const element = build();
    await settle();
    openSection('limits and retention');
    await settle();

    const selected = element.shadowRoot.querySelector('lightning-vertical-navigation');
    expect(selected.selectedItem).toBe('General');
    const limits = element.shadowRoot.querySelector(`section[data-box="${LIMITS_BOX}"]`);
    expect(limits.querySelector('[data-key="Import_Chunk_Size__c"]')).not.toBeNull();
  });

  it('shows a page with no boxes named in one box titled with the page name', async () => {
    const element = build();
    await settle();
    openSection('Duplicate Manager');
    await settle();

    expect(boxes(element)).toEqual([
      {
        id: 'Duplicate Manager',
        heading: 'Duplicate Manager',
        keys: ['Duplicate_Review']
      }
    ]);
    // A panel alone in a box of the same name keeps its heading for focus, hidden from view.
    const panelHeading = element.shadowRoot.querySelector('h3[data-key="Duplicate_Review"]');
    expect(panelHeading.className).toContain('slds-assistive-text');
  });

  it('shows the unsaved default note and Keep this setting inside the box', async () => {
    const model = consoleModel();
    const kept = model.sections[0].settings.find((one) => one.key === 'Delete_Empty_Households__c');
    kept.unsavedDefault = true;
    getConsoleModel.mockResolvedValue(model);
    const element = build();
    await settle();

    const box = element.shadowRoot.querySelector('section[data-box="Households"]');
    expect(
      box.querySelector('lightning-button[data-keep="Delete_Empty_Households__c"]')
    ).not.toBeNull();
    expect(element.shadowRoot.querySelectorAll('lightning-button[data-keep]')).toHaveLength(1);
  });

  it('keeps a panel heading visible when the box holds more than the panel', async () => {
    const element = build();
    await settle();

    const heading = element.shadowRoot.querySelector('h3[data-key="Household_Naming_Preview"]');
    expect(heading.className).toContain('slds-text-heading_small');
    expect(heading.className).not.toContain('slds-assistive-text');
  });

  it.each([
    ['Relationships', 'Relationships'],
    ['households', 'Households'],
    ['Household Names and Greetings', 'Household Names and Greetings'],
    ['People', 'People']
  ])('opens People and Households at the %s box when a link names it', async (requested, boxId) => {
    const scrollIntoView = jest.fn();
    const focus = jest.fn();
    const originalScroll = HTMLElement.prototype.scrollIntoView;
    const originalFocus = HTMLElement.prototype.focus;
    HTMLElement.prototype.scrollIntoView = scrollIntoView;
    HTMLElement.prototype.focus = focus;
    try {
      const element = build();
      await settle();
      openSection('General');
      await settle();
      openSection(requested);
      await settle();

      const selected = element.shadowRoot.querySelector('lightning-vertical-navigation');
      expect(selected.selectedItem).toBe(PAGE);
      const box = element.shadowRoot.querySelector(`section[data-box="${boxId}"]`);
      expect(scrollIntoView.mock.contexts).toContain(box);
      expect(focus.mock.contexts).toContain(box.querySelector('h2'));
    } finally {
      HTMLElement.prototype.scrollIntoView = originalScroll;
      HTMLElement.prototype.focus = originalFocus;
    }
  });

  it('shows the duplicate rules note on Duplicate Manager, not on People and Households', async () => {
    const element = build();
    await settle();

    let notes = element.shadowRoot.querySelector('c-settings-setup-notes');
    expect(notes ? notes.shadowRoot.querySelector('[data-key="duplicates"]') : null).toBeNull();

    openSection('Duplicate Manager');
    await settle();
    notes = element.shadowRoot.querySelector('c-settings-setup-notes');
    expect(notes.shadowRoot.querySelector('[data-key="duplicates"]')).not.toBeNull();
  });
});

/** Every Setting Definition row the packages ship, as the console's rows, by page. */
function shippedRowsByPage() {
  // Jest runs from the repository root (jest.config.js).
  const fs = require('fs');
  const path = require('path');
  const byPage = {};
  fs.readdirSync('packages').forEach((pkg) => {
    const dir = path.join('packages', pkg, 'main', 'default', 'customMetadata');
    if (!fs.existsSync(dir)) {
      return;
    }
    fs.readdirSync(dir)
      .filter((file) => file.startsWith('Setting_Definition.'))
      .forEach((file) => {
        const xml = fs.readFileSync(path.join(dir, file), 'utf8');
        const value = (field) => {
          const match = xml.match(
            new RegExp(`<field>${field}</field>\\s*<value[^>]*>([^<]*)</value>`)
          );
          return match ? match[1] : null;
        };
        const developerName = file.replace('Setting_Definition.', '').replace('.md-meta.xml', '');
        const component = value('Data_Type__c') === 'Component';
        const key = component ? developerName : value('Setting_Key__c');
        const page = value('Section__c');
        (byPage[page] = byPage[page] || []).push({ key, box: value('Box__c') });
      });
  });
  return byPage;
}

describe('settingsGroups against the shipped registry', () => {
  it('drops no shipped row on any page', () => {
    const byPage = shippedRowsByPage();

    expect(Object.keys(byPage).length).toBeGreaterThan(10);
    Object.entries(byPage).forEach(([page, rows]) => {
      const shown = groupRows(page, rows).flatMap((box) => box.rows);
      expect(shown).toHaveLength(rows.length);
    });
  });

  it('puts shipped rows in the boxes their rows name', () => {
    const byPage = shippedRowsByPage();
    const boxFor = (page, key) =>
      groupRows(page, byPage[page]).find((box) => box.rows.some((one) => one.key === key));

    expect(boxFor('Addresses', 'Contact_Address_Change_Behavior__c').id).toBe(
      'Address Upkeep and Verification'
    );
    expect(boxFor('Addresses', 'Address_Card_Fields__c').id).toBe('Address Card');
    expect(boxFor('General', 'Job_Notifications__c').id).toBe('Preferences');
    expect(boxFor('General', 'Import_Chunk_Size__c').id).toBe(LIMITS_BOX);
    const general = groupRows('General', byPage.General);
    expect(general[general.length - 1].id).toBe(LIMITS_BOX);
    // A module page's own closed box sits last and closed too, whatever its name.
    [
      ['Org Optimizer', 'Thresholds and Retention'],
      ['Projects', 'Request Due Dates'],
      ['Portals', 'Limits'],
      ['Forms', 'Limits']
    ].forEach(([page, name]) => {
      const onPage = groupRows(page, byPage[page]);
      expect(onPage[onPage.length - 1]).toMatchObject({ id: name, collapsible: true });
    });
    const duplicateBoxes = groupRows('Duplicate Manager', byPage['Duplicate Manager']);
    expect(duplicateBoxes).toHaveLength(1);
    expect(duplicateBoxes[0].id).toBe('Duplicate Manager');
    expect(duplicateBoxes[0].rows.map((one) => one.key)).toEqual(
      expect.arrayContaining([
        'Duplicate_Review',
        'Fuzzy_Match_Threshold__c',
        'Merge_Default_Rule__c'
      ])
    );
  });

  it('names every box in title case', () => {
    const small = new Set([
      'a',
      'an',
      'and',
      'for',
      'in',
      'of',
      'on',
      'or',
      'the',
      'to',
      'by',
      'with'
    ]);
    Object.values(shippedRowsByPage())
      .flat()
      .filter((one) => one.box)
      .forEach((one) => {
        one.box.split(' ').forEach((word, index) => {
          const lowerAllowed = index > 0 && small.has(word);
          expect(lowerAllowed || /^[A-Z0-9]/.test(word)).toBe(true);
        });
      });
  });
});

describe('settingsGroups', () => {
  it('drops no row, shows no empty box and puts Limits and Retention last', () => {
    const rows = [{ key: 'A', box: LIMITS_BOX }, { key: 'B', box: 'Rollup Timing' }, { key: 'C' }];

    const result = groupRows('Rollups', rows);

    expect(result.map((box) => box.id)).toEqual(['Rollup Timing', 'Rollups', LIMITS_BOX]);
    expect(result.map((box) => box.collapsible)).toEqual([false, false, true]);
    expect(groupRows('Volunteers', [])).toEqual([]);
  });

  it('finds a box only on a page the console has, ignoring case and spacing', () => {
    const sections = consoleModel().sections;
    expect(findBox(sections, ' relationships ')).toEqual({ page: PAGE, box: 'Relationships' });
    expect(findBox(sections, 'Nowhere')).toBeUndefined();
    expect(findBox(sections, '')).toBeUndefined();
  });

  it('names the box a setting shows in, its page name when the row names none', () => {
    const sections = consoleModel().sections;
    expect(boxOf(sections, 'General', 'Import_Chunk_Size__c')).toBe(LIMITS_BOX);
    expect(boxOf(sections, 'General', 'Not_Yet_Boxed__c')).toBe('General');
    expect(boxOf(sections, 'General', 'Missing__c')).toBeUndefined();
  });
});

import { createElement } from 'lwc';
import SettingsConsole from 'c/settingsConsole';
import { expectAccessible } from 'barn/a11y';
import { openPageReference } from '../settingsNavigation';
import OrganizationAddressSettings from 'c/organizationAddressSettings';
import BarnConfirmModal from 'c/barnConfirmModal';
import getConsoleModel from '@salesforce/apex/SettingsController.getConsoleModel';
import saveSettings from '@salesforce/apex/SettingsController.saveSettings';
import getRecentChanges from '@salesforce/apex/SettingsController.getRecentChanges';
import getSaveOutcome from '@salesforce/apex/SettingsController.getSaveOutcome';
import * as navigation from 'lightning/navigation';
import { EnclosingTabId, setTabIcon, setTabLabel } from 'lightning/platformWorkspaceApi';

jest.mock('@salesforce/label/c.Core_Format_Pair', () => ({ default: '{0}: {1}' }), {
  virtual: true
});

jest.mock(
  '@salesforce/label/c.Core_Settings_FeedbackLink',
  () => ({ default: 'Report a problem or give feedback' }),
  { virtual: true }
);
jest.mock(
  '@salesforce/label/c.Core_Settings_FeedbackAria',
  () => ({ default: 'Report a problem or give feedback (opens a new tab)' }),
  { virtual: true }
);
jest.mock(
  '@salesforce/label/c.Core_Settings_FeedbackUrl',
  () => ({ default: 'https://github.com/Nonprofit-Collaborative/BarnCRM/blob/main/SUPPORT.md' }),
  { virtual: true }
);
jest.mock('@salesforce/label/c.Core_Settings_HelpAria', () => ({ default: 'About {0}' }), {
  virtual: true
});

jest.mock(
  '@salesforce/label/c.Core_Settings_KeepDefaultAria',
  () => ({ default: 'Keep This Setting: {0}' }),
  { virtual: true }
);

jest.mock(
  '@salesforce/label/c.Core_Settings_OpenSectionButton',
  () => ({ default: 'Open this page' }),
  {
    virtual: true
  }
);
jest.mock('@salesforce/label/c.Core_Settings_OpenNamedButton', () => ({ default: 'Open {0}' }), {
  virtual: true
});

jest.mock('@salesforce/apex/SettingsController.getConsoleModel', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/SettingsController.saveSettings', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/SettingsController.getRecentChanges', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/SettingsController.getSaveOutcome', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock(
  '@salesforce/apex/SettingsController.getSetupChecks',
  () => ({ default: jest.fn().mockResolvedValue({}) }),
  { virtual: true }
);
// The naming panel is replaced by a stub so these tests see only the console's own work.
jest.mock('c/householdNamingSettings', () =>
  require('../../../../../test/jest-mocks/settingsConsole/householdNamingSettings')
);
jest.mock('c/organizationAddressSettings', () =>
  require('../../../../../test/jest-mocks/settingsConsole/organizationAddressSettings')
);

const ADDRESS_KEYS = [
  'Organization_Street__c',
  'Organization_Street_2__c',
  'Organization_City__c',
  'Organization_State__c',
  'Organization_Postal_Code__c',
  'Organization_Country__c'
];

/** An Organization section as the package ships it: the legal name, six part rows, the panel. */
function organizationWithAddressPanelModel() {
  const text = (key, label) => ({
    key,
    label,
    description: null,
    dataType: 'Text',
    section: 'Organization',
    component: null,
    helpUrl: null,
    value: 'x',
    checked: false,
    options: []
  });
  return {
    canEdit: true,
    sections: [
      {
        name: 'Organization',
        settings: [
          text('Organization_Legal_Name__c', 'Organization legal name'),
          {
            key: 'Core_Organization_Address',
            label: 'Organization address',
            description: 'Your mailing address.',
            dataType: 'Component',
            section: 'Organization',
            settingsObject: 'BarnCRM_Settings__c',
            component: 'organizationAddressSettings',
            navigationTarget: null,
            helpUrl: null,
            value: null,
            checked: false,
            options: []
          },
          ...ADDRESS_KEYS.map((key) => text(key, key))
        ]
      }
    ]
  };
}

const NAMING_KEYS = [
  'Household_Name_Pattern__c',
  'Formal_Greeting_Pattern__c',
  'Informal_Greeting_Pattern__c'
];

/** A Households section as the package ships it: three pattern rows, a checkbox, the panel. */
function householdsWithPanelModel() {
  const text = (key, label) => ({
    key,
    label,
    description: null,
    dataType: 'Text',
    section: 'Households',
    component: null,
    helpUrl: null,
    value: 'x',
    checked: false,
    options: []
  });
  return {
    canEdit: true,
    sections: [
      {
        name: 'Households',
        settings: [
          text('Household_Name_Pattern__c', 'Household name pattern'),
          text('Formal_Greeting_Pattern__c', 'Formal greeting pattern'),
          text('Informal_Greeting_Pattern__c', 'Informal greeting pattern'),
          {
            key: 'Include_Deceased_In_Name__c',
            label: 'Include deceased in name',
            description: null,
            dataType: 'Checkbox',
            section: 'Households',
            component: null,
            helpUrl: null,
            value: 'false',
            checked: false,
            options: []
          },
          {
            key: 'Household_Naming_Preview',
            label: 'Preview and recompute',
            description: null,
            dataType: 'Component',
            section: 'Households',
            settingsObject: 'BarnCRM_Settings__c',
            component: 'householdNamingSettings',
            navigationTarget: null,
            helpUrl: null,
            value: null,
            checked: false,
            options: []
          }
        ]
      }
    ]
  };
}

// Reached through the module namespace rather than by name: a wire adapter may only be named
// in a @wire decorator, and a test drives it through the stub's emit.
function openSection(name, key = 'c__section') {
  navigation.CurrentPageReference.emit({ state: { [key]: name } });
}

function model(canEdit) {
  return {
    canEdit,
    sections: [
      {
        name: 'Households',
        settings: [
          {
            key: 'Household_Name_Pattern__c',
            label: 'Household name pattern',
            description: 'How a household name is built.',
            dataType: 'Text',
            section: 'Households',
            component: null,
            helpUrl: 'https://example.invalid/docs/household-naming.md',
            value: 'The {LastName} Family',
            checked: false,
            options: []
          },
          {
            key: 'Auto_Create_Households__c',
            label: 'Create households automatically',
            description: 'Whether adding a person creates a household.',
            dataType: 'Checkbox',
            section: 'Households',
            component: null,
            helpUrl: null,
            value: 'true',
            checked: true,
            options: []
          },
          {
            key: 'Import_Chunk_Size__c',
            label: 'Rows per import chunk',
            description: 'How many rows an import processes at a time.',
            dataType: 'Number',
            section: 'Households',
            component: null,
            helpUrl: null,
            value: '200',
            checked: false,
            options: [],
            minValue: 1,
            maxValue: 2000
          }
        ]
      },
      {
        name: 'General',
        settings: [
          {
            key: 'Coexistence_Mode__c',
            label: 'How BarnCRM fits your org',
            description: 'Set after BarnCRM looks at your org.',
            dataType: 'Picklist',
            section: 'General',
            component: null,
            helpUrl: null,
            value: 'Standalone',
            checked: false,
            options: [
              { label: 'On its own', value: 'Standalone' },
              { label: 'Alongside Nonprofit Cloud', value: 'NonprofitCloud' }
            ]
          }
        ]
      },
      {
        name: 'Giving',
        settings: [
          {
            key: 'Giving_Settings_Page',
            label: 'Gift entry and receipts',
            description: 'The Giving module keeps its settings on its own page.',
            dataType: 'Component',
            section: 'Giving',
            settingsObject: 'Giving_Settings__c',
            component: null,
            navigationTarget: 'Giving_Settings',
            helpUrl: null,
            value: null,
            checked: false,
            options: []
          }
        ]
      },
      {
        name: 'Defaults',
        settings: [
          {
            key: 'Default_Fund__c',
            label: 'Default fund',
            description: 'The fund a gift goes to when nobody chooses one.',
            dataType: 'Record',
            section: 'Defaults',
            objectApiName: 'Fund__c',
            component: null,
            helpUrl: null,
            value: 'a01000000000001AAA',
            checked: false,
            options: []
          },
          {
            key: 'Program_Record_Types__c',
            label: 'Program record types',
            description: 'Which kinds of program count.',
            dataType: 'RecordTypeList',
            section: 'Defaults',
            objectApiName: 'Program__c',
            component: null,
            helpUrl: null,
            value: 'Donation',
            checked: false,
            options: [
              { label: 'Donation', value: 'Donation' },
              { label: 'Major Gift', value: 'Major_Gift' }
            ]
          }
        ]
      },
      {
        name: 'Org Checkup',
        settings: [
          {
            key: 'Health_Check_Panel',
            label: 'Org Checkup',
            description: 'What BarnCRM found in your org.',
            dataType: 'Component',
            section: 'Org Checkup',
            settingsObject: 'BarnCRM_Settings__c',
            component: 'notAComponentInThisBuild',
            navigationTarget: null,
            helpUrl: null,
            value: null,
            checked: false,
            options: []
          }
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

/** The save bar (c-barn-save-bar) asks for a save; its own buttons are its own tests' business. */
function saveBar(element) {
  return element.shadowRoot.querySelector('c-barn-save-bar');
}

function clickSave(element) {
  saveBar(element).dispatchEvent(new CustomEvent('save'));
}

function settle() {
  // eslint-disable-next-line @lwc/lwc/no-async-operation
  return new Promise((resolve) => setTimeout(resolve, 0));
}

describe('c-settings-console', () => {
  beforeEach(() => {
    getConsoleModel.mockResolvedValue(model(true));
    saveSettings.mockResolvedValue(model(true));
    getRecentChanges.mockResolvedValue([]);
  });

  afterEach(() => {
    jest.clearAllMocks();
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
  });

  it('shows the first section with its controls and help', async () => {
    const element = build();
    await settle();

    const navItems = element.shadowRoot.querySelectorAll('lightning-vertical-navigation-item-icon');
    expect(navItems).toHaveLength(5);

    const inputs = element.shadowRoot.querySelectorAll('lightning-input');
    expect(inputs).toHaveLength(3);
    expect(inputs[0].value).toBe('The {LastName} Family');
    expect(inputs[1].checked).toBe(true);

    // Learn More is c-barn-help's own link, apart from the description (no glued text).
    const help = element.shadowRoot.querySelector('c-barn-help');
    expect(help.learnMoreUrl).toContain('household-naming.md');
    await expectAccessible(element);
  });

  it('asks for the settings and the recent changes together, not one after the other', async () => {
    let finishModel;
    getConsoleModel.mockReturnValue(
      new Promise((resolve) => {
        finishModel = () => resolve(model(true));
      })
    );
    build();
    await settle();

    expect(getConsoleModel).toHaveBeenCalledTimes(1);
    expect(getRecentChanges).toHaveBeenCalledTimes(1);
    finishModel();
    await settle();
  });

  describe('Recent Changes', () => {
    const change = {
      id: 'a01',
      settingName: 'Fiscal year start month',
      oldValue: '1',
      newValue: '7',
      changedBy: 'Maria',
      changedAt: '2026-10-01T12:00:00.000Z'
    };

    function recentBlock(element) {
      return (
        Array.from(element.shadowRoot.querySelectorAll('h2')).find((heading) =>
          heading.textContent.includes('Core_Settings_RecentChangesHeading')
        ) || null
      );
    }

    beforeEach(() => {
      getRecentChanges.mockResolvedValue([change]);
    });

    it('shows on the General section', async () => {
      const element = build();
      await settle();
      openSection('General');
      await settle();

      expect(recentBlock(element)).not.toBeNull();
      expect(element.shadowRoot.querySelector('lightning-datatable')).not.toBeNull();
    });

    it('does not show on any other section', async () => {
      const element = build();
      await settle();

      // The console opens on the first section, which is not General.
      expect(recentBlock(element)).toBeNull();
      expect(element.shadowRoot.querySelector('lightning-datatable')).toBeNull();

      openSection('General');
      await settle();
      expect(recentBlock(element)).not.toBeNull();

      openSection('Households');
      await settle();
      expect(recentBlock(element)).toBeNull();
    });

    it('does not show when a search result jumps to another section', async () => {
      const element = build();
      await settle();
      openSection('General');
      await settle();

      element.shadowRoot.querySelector('c-settings-search').dispatchEvent(
        new CustomEvent('settingselect', {
          detail: { section: 'Households', key: 'Include_Deceased_In_Name__c' }
        })
      );
      await settle();

      expect(recentBlock(element)).toBeNull();
    });
  });

  it('links to the feedback page in a new tab', async () => {
    const element = build();
    await settle();

    const link = [...element.shadowRoot.querySelectorAll('a')].find(
      (a) => a.textContent.trim() === 'Report a problem or give feedback'
    );
    expect(link).toBeTruthy();
    expect(link.getAttribute('href')).toBe(
      'https://github.com/Nonprofit-Collaborative/BarnCRM/blob/main/SUPPORT.md'
    );
    expect(link.getAttribute('target')).toBe('_blank');
    expect(link.getAttribute('rel')).toContain('noopener');
    expect(link.getAttribute('aria-label')).toBe(
      'Report a problem or give feedback (opens a new tab)'
    );
  });

  it('sends only the settings Maria changed', async () => {
    const element = build();
    await settle();

    const input = element.shadowRoot.querySelector('lightning-input');
    input.value = 'The {LastName} Household';
    input.dispatchEvent(new CustomEvent('change'));
    await settle();

    expect(saveBar(element).dirtyCount).toBe(1);
    clickSave(element);
    await settle();

    expect(saveSettings).toHaveBeenCalledWith({
      values: { Household_Name_Pattern__c: 'The {LastName} Household' }
    });
    expect(element.shadowRoot.querySelector('p[role="status"]')).not.toBeNull();
  });

  it('throws away unsaved edits when Maria discards them', async () => {
    const element = build();
    await settle();

    const input = element.shadowRoot.querySelector('lightning-input');
    input.value = 'Something else';
    input.dispatchEvent(new CustomEvent('change'));
    await settle();

    saveBar(element).dispatchEvent(new CustomEvent('discard'));
    await settle();

    expect(saveSettings).not.toHaveBeenCalled();
    expect(element.shadowRoot.querySelector('lightning-input').value).toBe('The {LastName} Family');
  });

  it('tells David which permission he needs and offers him no Save button', async () => {
    getConsoleModel.mockResolvedValue(model(false));
    const element = build();
    await settle();

    const notice = element.shadowRoot.querySelector('[data-id="read-only"]');
    expect(notice.message).toContain('Core_Settings_ReadOnlyNotice');
    expect(element.shadowRoot.querySelectorAll('lightning-button')).toHaveLength(0);
    element.shadowRoot.querySelectorAll('lightning-input').forEach((input) => {
      expect(input.disabled).toBe(true);
    });
  });

  it('shows Save and Discard Changes to an editor everywhere but on Integrations', async () => {
    getConsoleModel.mockResolvedValue({
      canEdit: true,
      sections: [...model(true).sections, { name: 'Integrations', settings: [] }]
    });
    const element = build();
    await settle();

    expect(saveBar(element)).not.toBeNull();

    openSection('Integrations');
    await settle();

    expect(saveBar(element)).toBeNull();
  });

  it('opens the section a search result points at', async () => {
    const element = build();
    await settle();

    const search = element.shadowRoot.querySelector('c-settings-search');
    search.dispatchEvent(
      new CustomEvent('settingselect', {
        detail: { section: 'General', key: 'Coexistence_Mode__c' }
      })
    );
    await settle();

    const combobox = element.shadowRoot.querySelector('lightning-combobox[data-kind]');
    expect(combobox).not.toBeNull();
    expect(combobox.value).toBe('Standalone');
  });

  it('leaves the tab alone outside a console', async () => {
    build();
    await settle();

    expect(setTabLabel).not.toHaveBeenCalled();
    expect(setTabIcon).not.toHaveBeenCalled();
  });

  it('names the console tab for the section on screen', async () => {
    const element = build();
    EnclosingTabId.emit('tab0');
    await settle();

    expect(setTabLabel).toHaveBeenLastCalledWith('tab0', 'c.Core_Settings_Title: Households');
    expect(setTabIcon).toHaveBeenCalledWith('tab0', 'standard:settings', {
      iconAlt: 'c.Core_Settings_Title: Households'
    });

    element.shadowRoot
      .querySelector('c-settings-search')
      .dispatchEvent(new CustomEvent('settingselect', { detail: { section: 'General' } }));
    await settle();

    expect(setTabLabel).toHaveBeenLastCalledWith('tab0', 'c.Core_Settings_Title: General');
  });

  it('scrolls to and focuses the setting a search result names', async () => {
    const element = build();
    await settle();
    const focus = jest.fn();
    const scrollIntoView = jest.fn();
    const originalFocus = HTMLElement.prototype.focus;
    const originalScroll = HTMLElement.prototype.scrollIntoView;
    HTMLElement.prototype.focus = focus;
    HTMLElement.prototype.scrollIntoView = scrollIntoView;
    try {
      const search = element.shadowRoot.querySelector('c-settings-search');
      search.dispatchEvent(
        new CustomEvent('settingselect', {
          detail: { section: 'General', key: 'Coexistence_Mode__c' }
        })
      );
      await settle();
    } finally {
      HTMLElement.prototype.focus = originalFocus;
      HTMLElement.prototype.scrollIntoView = originalScroll;
    }

    expect(scrollIntoView).toHaveBeenCalledTimes(1);
    expect(focus).toHaveBeenCalledTimes(1);
    expect(focus.mock.instances[0].dataset.key).toBe('Coexistence_Mode__c');
  });

  it('opens the section a setup step asked for', async () => {
    const element = build();
    openSection('General');
    await settle();

    const combobox = element.shadowRoot.querySelector('lightning-combobox[data-kind]');
    expect(combobox).not.toBeNull();
    expect(combobox.value).toBe('Standalone');
  });

  it('opens the section a namespaced link asked for', async () => {
    const element = build();
    openSection('General', 'barn__section');
    await settle();

    const combobox = element.shadowRoot.querySelector('lightning-combobox[data-kind]');
    expect(combobox).not.toBeNull();
    expect(combobox.value).toBe('Standalone');
  });

  it('puts the Setup note of the open section at the top of it', async () => {
    const element = build();
    await settle();

    const notes = element.shadowRoot.querySelector('c-settings-setup-notes');
    expect(notes.section).toBe('Households');

    openSection('General');
    await settle();
    expect(notes.section).toBe('General');
  });

  it('shows every module section', async () => {
    const row = (key, section, module) => ({
      key,
      label: key,
      description: null,
      dataType: 'Text',
      section,
      module,
      component: null,
      helpUrl: null,
      value: 'x',
      checked: false,
      options: []
    });
    getConsoleModel.mockResolvedValue({
      canEdit: true,
      sections: [
        { name: 'General', settings: [row('Coexistence_Mode__c', 'General', 'Core')] },
        { name: 'Rollups', settings: [row('Rollup_Mode_Default__c', 'Rollups', 'Rollups')] }
      ]
    });
    const element = createElement('c-settings-console', { is: SettingsConsole });
    document.body.appendChild(element);
    await settle();

    const navItems = element.shadowRoot.querySelectorAll('lightning-vertical-navigation-item-icon');
    expect(navItems).toHaveLength(2);
    expect(element.shadowRoot.querySelector('c-settings-search')).not.toBeNull();
  });

  // The Rollup Builder module has no settings tab of its own: BarnCRM Settings, opened on the
  // Rollups section, shows both its settings and the link to the Builder.
  it('shows every Rollups row in the main console when a link opens that section', async () => {
    const pick = (key) => ({
      key,
      label: key,
      description: null,
      dataType: 'Picklist',
      section: 'Rollups',
      module: 'Rollups',
      component: null,
      helpUrl: null,
      value: 'Both',
      checked: false,
      options: [{ label: 'Both', value: 'Both' }]
    });
    getConsoleModel.mockResolvedValue({
      canEdit: true,
      sections: [
        { name: 'General', settings: [] },
        {
          name: 'Rollups',
          settings: [
            pick('Rollup_Mode_Default__c'),
            pick('Rollup_Processing__c'),
            {
              key: 'Rollup_Definitions',
              label: 'Rollups',
              description: null,
              dataType: 'Component',
              section: 'Rollups',
              module: 'Rollups',
              component: null,
              navigationTarget: 'Rollup_Builder',
              navigationLabel: 'Rollup Builder',
              helpUrl: null,
              value: null,
              checked: false,
              options: []
            }
          ]
        }
      ]
    });
    const element = createElement('c-settings-console', { is: SettingsConsole });
    document.body.appendChild(element);
    openSection('Rollups');
    await settle();

    expect(element.shadowRoot.querySelectorAll('[data-kind="Picklist"]')).toHaveLength(2);
    const button = element.shadowRoot.querySelector('lightning-button[data-target]');
    expect(button.label).toBe('Open Rollup Builder');
    expect(button.dataset.target).toBe('Rollup_Builder');
    expect(element.shadowRoot.querySelector('c-settings-search')).not.toBeNull();
  });

  it('opens an object tab when a module row names an object', async () => {
    getConsoleModel.mockResolvedValue({
      canEdit: true,
      sections: [
        { name: 'General', settings: [] },
        {
          name: 'Forms',
          settings: [
            {
              key: 'Forms_Page',
              label: 'Forms',
              description: null,
              dataType: 'Component',
              section: 'Forms',
              module: 'Forms',
              component: null,
              navigationTarget: 'Form__c',
              navigationLabel: 'Forms',
              helpUrl: null,
              value: null,
              checked: false,
              options: []
            }
          ]
        }
      ]
    });
    const element = createElement('c-settings-console', { is: SettingsConsole });
    document.body.appendChild(element);
    openSection('Forms');
    await settle();

    const button = element.shadowRoot.querySelector('lightning-button[data-target]');
    expect(button.label).toBe('Open Forms');
    expect(button.dataset.target).toBe('Form__c');
    expect(openPageReference('Form__c')).toEqual({
      type: 'standard__objectPage',
      attributes: { objectApiName: 'Form__c', actionName: 'home' }
    });
    expect(openPageReference('Rollup_Builder')).toEqual({
      type: 'standard__navItemPage',
      attributes: { apiName: 'Rollup_Builder' }
    });
  });

  it('shows a value from Setup read only, above the rows it heads, and never sends it', async () => {
    const row = (key, dataType, value) => ({
      key,
      label: key,
      description: null,
      dataType,
      section: 'Organization',
      module: 'Core',
      component: null,
      helpUrl: null,
      value,
      checked: false,
      options: []
    });
    getConsoleModel.mockResolvedValue({
      canEdit: true,
      sections: [
        {
          name: 'Organization',
          settings: [
            row('Name', 'SetupValue', 'Barn Rescue'),
            row('Organization_Legal_Name__c', 'Text', 'Barn Rescue Inc.')
          ]
        }
      ]
    });
    const element = build();
    await settle();

    const inputs = element.shadowRoot.querySelectorAll('lightning-input');
    expect(inputs).toHaveLength(2);
    expect(inputs[0].dataset.kind).toBe('SetupValue');
    expect(inputs[0].value).toBe('Barn Rescue');
    expect(inputs[0].readOnly).toBe(true);
    expect(inputs[0].fieldLevelHelp).toBe('c.Core_Settings_FromSetupHelp');
    // The value's own Setup page opens in a new tab; an editable row has no Setup link.
    const links = element.shadowRoot.querySelectorAll('[data-id="open-setup"]');
    expect(links).toHaveLength(1);
    expect(links[0].getAttribute('href')).toBe('/lightning/setup/CompanyProfileInfo/home');
    expect(links[0].getAttribute('target')).toBe('_blank');
    expect(links[0].getAttribute('rel')).toBe('noopener noreferrer');
    expect(inputs[1].dataset.key).toBe('Organization_Legal_Name__c');
    expect(inputs[1].readOnly).toBeFalsy();

    inputs[1].value = 'Barn Rescue Society';
    inputs[1].dispatchEvent(new CustomEvent('change'));
    await settle();
    clickSave(element);
    await settle();

    expect(saveSettings).toHaveBeenCalledWith({
      values: { Organization_Legal_Name__c: 'Barn Rescue Society' }
    });
  });

  it('offers a module its own page instead of trying to render it', async () => {
    const element = build();
    openSection('Giving');
    await settle();

    const button = element.shadowRoot.querySelector('lightning-button[data-target]');
    expect(button).not.toBeNull();
    expect(button.dataset.target).toBe('Giving_Settings');
    expect(button.label).toBe('Open this page');
  });

  it('names the page its button opens when the row says what it is called', async () => {
    const named = model(true);
    named.sections.find((s) => s.name === 'Giving').settings[0].navigationLabel = 'Rollup Builder';
    getConsoleModel.mockResolvedValue(named);
    const element = build();
    openSection('Giving');
    await settle();

    const button = element.shadowRoot.querySelector('lightning-button[data-target]');
    expect(button.label).toBe('Open Rollup Builder');
  });

  it('says so plainly when the module that brings a panel is not installed', async () => {
    const element = build();
    openSection('Org Checkup');
    await settle();

    const notice = element.shadowRoot.querySelector('p[role="status"]');
    expect(notice.textContent).toContain('Core_Settings_ComponentNotInstalled');
  });

  it('puts each description behind an info icon named for its setting (UX PR 6)', async () => {
    const element = build();
    await settle();

    const groups = element.shadowRoot.querySelectorAll('div[role="group"]');
    expect(groups).toHaveLength(3);
    expect(groups[0].getAttribute('aria-label')).toBe('Household name pattern');
    const help = groups[0].querySelector('c-barn-help');
    expect(help.content).toContain('How a household name is built.');
    expect(help.alternativeText).toBe('About Household name pattern');
    // No description is printed as a paragraph any more.
    expect(element.shadowRoot.querySelector('.slds-form-element__help')).toBeNull();
  });

  it('lets Maria pick a record and tick record types instead of typing identifiers', async () => {
    const element = build();
    openSection('Defaults');
    await settle();

    expect(element.shadowRoot.querySelectorAll('lightning-input')).toHaveLength(0);
    const picker = element.shadowRoot.querySelector('lightning-record-picker');
    expect(picker.objectApiName).toBe('Fund__c');
    expect(picker.value).toBe('a01000000000001AAA');
    const boxes = element.shadowRoot.querySelector('lightning-checkbox-group');
    expect(boxes.value).toEqual(['Donation']);
    expect(boxes.options).toHaveLength(2);

    picker.dispatchEvent(new CustomEvent('change', { detail: { recordId: 'a01000000000002AAA' } }));
    boxes.dispatchEvent(
      new CustomEvent('change', { detail: { value: ['Donation', 'Major_Gift'] } })
    );
    await settle();
    clickSave(element);
    await settle();

    expect(saveSettings).toHaveBeenCalledWith({
      values: {
        Default_Fund__c: 'a01000000000002AAA',
        Program_Record_Types__c: 'Donation,Major_Gift'
      }
    });
  });

  it('clears a picked record and unticks every record type to empty', async () => {
    const element = build();
    openSection('Defaults');
    await settle();

    element.shadowRoot
      .querySelector('lightning-record-picker')
      .dispatchEvent(new CustomEvent('change', { detail: { recordId: null } }));
    element.shadowRoot
      .querySelector('lightning-checkbox-group')
      .dispatchEvent(new CustomEvent('change', { detail: { value: [] } }));
    await settle();

    expect(element.shadowRoot.querySelector('lightning-checkbox-group').value).toEqual([]);
    clickSave(element);
    await settle();

    expect(saveSettings).toHaveBeenCalledWith({
      values: { Default_Fund__c: '', Program_Record_Types__c: '' }
    });
  });

  it('lets Maria tick the Address fields the card shows instead of typing API names', async () => {
    getConsoleModel.mockResolvedValue({
      canEdit: true,
      sections: [
        {
          name: 'Addresses',
          settings: [
            {
              key: 'Address_Card_Fields__c',
              label: 'Address Card Fields',
              description: 'Tick the Address fields to show on every address.',
              dataType: 'FieldList',
              section: 'Addresses',
              objectApiName: 'Address__c',
              component: null,
              helpUrl: null,
              value: '',
              checked: false,
              options: [
                { label: 'Address Number', value: 'Name' },
                { label: 'Verification Status', value: 'Verification_Status__c' }
              ]
            }
          ]
        }
      ]
    });
    const element = build();
    openSection('Addresses');
    await settle();

    const boxes = element.shadowRoot.querySelector('lightning-checkbox-group');
    expect(boxes.options).toHaveLength(2);
    expect(boxes.value).toEqual([]);
    boxes.dispatchEvent(
      new CustomEvent('change', { detail: { value: ['Verification_Status__c', 'Name'] } })
    );
    await settle();
    clickSave(element);
    await settle();

    expect(saveSettings).toHaveBeenCalledWith({
      values: { Address_Card_Fields__c: 'Verification_Status__c,Name' }
    });
  });

  it('shows a Picklist From Field row as a dropdown of its options and saves the choice', async () => {
    getConsoleModel.mockResolvedValue({
      canEdit: true,
      sections: [
        {
          name: 'Giving',
          settings: [
            {
              key: 'Gift_Transaction_Mirror_Status__c',
              label: 'Gift Transaction mirror paid status',
              description: 'The Status your paid Gift Transactions have.',
              dataType: 'PicklistFromField',
              section: 'Giving',
              component: null,
              helpUrl: null,
              value: 'Paid',
              checked: false,
              options: [
                { label: 'Paid', value: 'Paid' },
                { label: 'Pending', value: 'Pending' }
              ]
            }
          ]
        }
      ]
    });
    const element = build();
    openSection('Giving');
    await settle();

    const combobox = element.shadowRoot.querySelector(
      'lightning-combobox[data-key="Gift_Transaction_Mirror_Status__c"]'
    );
    expect(combobox.options).toHaveLength(2);
    expect(combobox.value).toBe('Paid');
    combobox.dispatchEvent(new CustomEvent('change', { detail: { value: 'Pending' } }));
    await settle();
    clickSave(element);
    await settle();

    expect(saveSettings).toHaveBeenCalledWith({
      values: { Gift_Transaction_Mirror_Status__c: 'Pending' }
    });
  });

  it('lets Maria choose one record type for organizations, or none', async () => {
    getConsoleModel.mockResolvedValue({
      canEdit: true,
      sections: [
        {
          name: 'Defaults',
          settings: [
            {
              key: 'Organization_Record_Type__c',
              label: 'Record type for organizations',
              description: 'Accounts of this record type are treated as organizations.',
              dataType: 'RecordType',
              section: 'Defaults',
              objectApiName: 'Account',
              component: null,
              helpUrl: null,
              value: 'Business_Account',
              checked: false,
              options: [
                { label: 'Business Account', value: 'Business_Account' },
                { label: 'No record type', value: 'Master' }
              ]
            }
          ]
        }
      ]
    });
    const element = build();
    openSection('Defaults');
    await settle();

    expect(element.shadowRoot.querySelector('lightning-checkbox-group')).toBeNull();
    const choice = element.shadowRoot.querySelector('lightning-combobox[data-kind]');
    expect(choice.value).toBe('Business_Account');
    expect(choice.options.map((option) => option.label)).toEqual([
      'Business Account',
      'No record type'
    ]);
    choice.dispatchEvent(new CustomEvent('change', { detail: { value: 'Master' } }));
    await settle();
    clickSave(element);
    await settle();

    expect(saveSettings).toHaveBeenCalledWith({
      values: { Organization_Record_Type__c: 'Master' }
    });
  });

  it('says the page could not load rather than showing nothing', async () => {
    getConsoleModel.mockRejectedValue(new Error('no'));
    const element = build();
    await settle();

    const message = element.shadowRoot.querySelector('p[role="status"]');
    expect(message.textContent).toContain('Core_Settings_LoadErrorMessage');
  });

  it('gives a number its range, and sends nothing while a number is outside it', async () => {
    const element = build();
    await settle();

    const input = element.shadowRoot.querySelector('lightning-input[data-kind="Number"]');
    expect(input.min).toBe(1);
    expect(input.max).toBe(2000);

    input.value = '5000';
    input.dispatchEvent(new CustomEvent('change'));
    input.reportValidity = jest.fn(() => false);
    await settle();

    clickSave(element);
    await settle();

    expect(input.reportValidity).toHaveBeenCalled();
    expect(saveSettings).not.toHaveBeenCalled();
    expect(element.shadowRoot.querySelector('p[role="status"]').textContent).toContain(
      'Core_Settings_NumberOutOfRangeOnPage'
    );

    input.reportValidity = jest.fn(() => true);
    clickSave(element);
    await settle();

    expect(saveSettings).toHaveBeenCalledWith({ values: { Import_Chunk_Size__c: '5000' } });
  });

  describe('Households naming patterns', () => {
    beforeEach(() => {
      getConsoleModel.mockResolvedValue(householdsWithPanelModel());
    });

    it('shows the naming panel and not the three plain pattern rows', async () => {
      const element = build();
      await settle();

      const labels = Array.from(element.shadowRoot.querySelectorAll('div[role="group"]')).map(
        (group) => group.getAttribute('aria-label')
      );
      expect(labels).toEqual(['Include deceased in name', 'Preview and recompute']);
      NAMING_KEYS.forEach((key) => {
        expect(element.shadowRoot.querySelector(`[data-key="${key}"]`)).toBeNull();
      });
      expect(
        element.shadowRoot.querySelector('h3[data-key="Household_Naming_Preview"]')
      ).not.toBeNull();
    });

    it('renders the panel itself, not the not-installed notice', async () => {
      const element = build();
      await settle();

      // Core's panels are static imports, so a known name renders on the first pass.
      expect(element.shadowRoot.querySelector('[data-panel]')).not.toBeNull();
      expect(element.shadowRoot.querySelector('p[role="status"]')).toBeNull();
    });

    it('lands a search for a naming pattern on the panel', async () => {
      const element = build();
      await settle();
      const focus = jest.fn();
      const scrollIntoView = jest.fn();
      const originalFocus = HTMLElement.prototype.focus;
      const originalScroll = HTMLElement.prototype.scrollIntoView;
      HTMLElement.prototype.focus = focus;
      HTMLElement.prototype.scrollIntoView = scrollIntoView;
      try {
        element.shadowRoot.querySelector('c-settings-search').dispatchEvent(
          new CustomEvent('settingselect', {
            detail: { section: 'Households', key: 'Formal_Greeting_Pattern__c' }
          })
        );
        await settle();
      } finally {
        HTMLElement.prototype.focus = originalFocus;
        HTMLElement.prototype.scrollIntoView = originalScroll;
      }

      expect(scrollIntoView).toHaveBeenCalledTimes(1);
      expect(focus).toHaveBeenCalledTimes(1);
      expect(focus.mock.instances[0].dataset.key).toBe('Household_Naming_Preview');
    });

    it('still lands a search for another Households setting on that setting', async () => {
      const element = build();
      await settle();
      const focus = jest.fn();
      const originalFocus = HTMLElement.prototype.focus;
      const originalScroll = HTMLElement.prototype.scrollIntoView;
      HTMLElement.prototype.focus = focus;
      HTMLElement.prototype.scrollIntoView = jest.fn();
      try {
        element.shadowRoot.querySelector('c-settings-search').dispatchEvent(
          new CustomEvent('settingselect', {
            detail: { section: 'Households', key: 'Include_Deceased_In_Name__c' }
          })
        );
        await settle();
      } finally {
        HTMLElement.prototype.focus = originalFocus;
        HTMLElement.prototype.scrollIntoView = originalScroll;
      }

      expect(focus.mock.instances[0].dataset.key).toBe('Include_Deceased_In_Name__c');
    });

    // A saved switch can change what a panel shows (Seasonal Addresses schedules the swap the
    // panel below it reports on), so a successful save asks each mounted panel to re-read.
    it('asks a mounted panel to refresh after a save', async () => {
      const general = {
        canEdit: true,
        sections: [
          {
            name: 'General',
            settings: [
              {
                key: 'Fiscal_Year_Start_Month__c',
                label: 'Fiscal year start month',
                description: null,
                dataType: 'Text',
                section: 'General',
                settingsObject: 'BarnCRM_Settings__c',
                component: null,
                navigationTarget: null,
                helpUrl: null,
                value: '1',
                checked: false,
                options: []
              },
              {
                key: 'Organization_Address_Panel',
                label: 'Organization Address',
                description: null,
                dataType: 'Component',
                section: 'General',
                settingsObject: 'BarnCRM_Settings__c',
                component: 'organizationAddressSettings',
                navigationTarget: null,
                helpUrl: null,
                value: null,
                checked: false,
                options: []
              }
            ]
          }
        ]
      };
      getConsoleModel.mockResolvedValue(general);
      saveSettings.mockResolvedValue(general);
      OrganizationAddressSettings.refreshCount = 0;
      const element = build();
      await settle();
      await settle();

      const input = element.shadowRoot.querySelector('lightning-input');
      input.value = '7';
      input.dispatchEvent(new CustomEvent('change'));
      await settle();
      expect(OrganizationAddressSettings.refreshCount).toBe(0);

      clickSave(element);
      await settle();
      await settle();

      expect(saveSettings).toHaveBeenCalledWith({ values: { Fiscal_Year_Start_Month__c: '7' } });
      expect(OrganizationAddressSettings.refreshCount).toBe(1);
    });

    it('does not refresh the panels when a save fails', async () => {
      const general = {
        canEdit: true,
        sections: [
          {
            name: 'General',
            settings: [
              {
                key: 'Fiscal_Year_Start_Month__c',
                label: 'Fiscal year start month',
                description: null,
                dataType: 'Text',
                section: 'General',
                settingsObject: 'BarnCRM_Settings__c',
                component: null,
                navigationTarget: null,
                helpUrl: null,
                value: '1',
                checked: false,
                options: []
              },
              {
                key: 'Organization_Address_Panel',
                label: 'Organization Address',
                description: null,
                dataType: 'Component',
                section: 'General',
                settingsObject: 'BarnCRM_Settings__c',
                component: 'organizationAddressSettings',
                navigationTarget: null,
                helpUrl: null,
                value: null,
                checked: false,
                options: []
              }
            ]
          }
        ]
      };
      getConsoleModel.mockResolvedValue(general);
      saveSettings.mockRejectedValue({ body: { message: 'No access' } });
      OrganizationAddressSettings.refreshCount = 0;
      const element = build();
      await settle();
      await settle();

      const input = element.shadowRoot.querySelector('lightning-input');
      input.value = '7';
      input.dispatchEvent(new CustomEvent('change'));
      await settle();

      clickSave(element);
      await settle();
      await settle();

      expect(OrganizationAddressSettings.refreshCount).toBe(0);
    });

    it('keeps the plain pattern rows when the section has no naming panel', async () => {
      const withoutPanel = householdsWithPanelModel();
      withoutPanel.sections[0].settings = withoutPanel.sections[0].settings.filter(
        (setting) => setting.dataType !== 'Component'
      );
      getConsoleModel.mockResolvedValue(withoutPanel);
      const element = build();
      await settle();

      NAMING_KEYS.forEach((key) => {
        expect(element.shadowRoot.querySelector(`[data-key="${key}"]`)).not.toBeNull();
      });
    });
  });

  describe('Organization address', () => {
    beforeEach(() => {
      getConsoleModel.mockResolvedValue(organizationWithAddressPanelModel());
    });

    it('shows one address panel in place of the six part rows', async () => {
      const element = build();
      await settle();

      const labels = Array.from(element.shadowRoot.querySelectorAll('div[role="group"]')).map(
        (group) => group.getAttribute('aria-label')
      );
      expect(labels).toEqual(['Organization legal name', 'Organization address']);
      ADDRESS_KEYS.forEach((key) => {
        expect(element.shadowRoot.querySelector(`[data-key="${key}"]`)).toBeNull();
      });
      expect(
        element.shadowRoot.querySelector('h3[data-key="Core_Organization_Address"]')
      ).not.toBeNull();
    });

    it('lands a search for an address part on the address panel', async () => {
      const element = build();
      await settle();
      const focus = jest.fn();
      const originalFocus = HTMLElement.prototype.focus;
      const originalScroll = HTMLElement.prototype.scrollIntoView;
      HTMLElement.prototype.focus = focus;
      HTMLElement.prototype.scrollIntoView = jest.fn();
      try {
        element.shadowRoot.querySelector('c-settings-search').dispatchEvent(
          new CustomEvent('settingselect', {
            detail: { section: 'Organization', key: 'Organization_City__c' }
          })
        );
        await settle();
      } finally {
        HTMLElement.prototype.focus = originalFocus;
        HTMLElement.prototype.scrollIntoView = originalScroll;
      }

      expect(focus.mock.instances[0].dataset.key).toBe('Core_Organization_Address');
    });

    it('refreshes Recent changes when the address panel saves', async () => {
      const element = build();
      await settle();
      getRecentChanges.mockClear();

      const panel = element.shadowRoot.querySelector('[data-panel]');
      panel.dispatchEvent(new CustomEvent('settingssaved'));
      await settle();

      expect(getRecentChanges).toHaveBeenCalledTimes(1);
    });
  });

  describe('Keeping a shown default (RM1)', () => {
    /** General with two defaults nobody saved (a picklist and a number) and a saved picklist. */
    function defaultsModel(canEdit, unsaved = true) {
      const row = (key, dataType, value, unsavedDefault) => ({
        key,
        label: key,
        description: null,
        dataType,
        section: 'General',
        component: null,
        helpUrl: null,
        value,
        checked: false,
        options: [
          { label: 'On its own', value: 'Standalone' },
          { label: 'Alongside NPSP', value: 'NPSP' }
        ],
        unsavedDefault
      });
      return {
        canEdit,
        sections: [
          {
            name: 'General',
            settings: [
              row('Coexistence_Mode__c', 'Picklist', 'Standalone', unsaved),
              row('Stale_Record_Years__c', 'Number', '5', true),
              row('Error_Digest_Frequency__c', 'Picklist', 'Weekly', false)
            ]
          }
        ]
      };
    }

    const notes = (element) =>
      Array.from(element.shadowRoot.querySelectorAll('[data-default-note]')).map(
        (note) => note.dataset.defaultNote
      );
    const keepButton = (element, key) =>
      element.shadowRoot.querySelector(`lightning-button[data-keep="${key}"]`);

    it('offers to keep only a default nobody has saved', async () => {
      getConsoleModel.mockResolvedValue(defaultsModel(true));
      const element = build();
      await settle();

      expect(notes(element)).toEqual(['Coexistence_Mode__c', 'Stale_Record_Years__c']);
      const button = keepButton(element, 'Coexistence_Mode__c');
      expect(button.label).toBe('c.Core_Settings_KeepDefaultButton');
      expect(button.ariaLabel || button.getAttribute('aria-label')).toBe(
        'Keep This Setting: Coexistence_Mode__c'
      );
      expect(keepButton(element, 'Error_Digest_Frequency__c')).toBeNull();
    });

    it('says Not set under a blank date and time, and nothing once it has a value', async () => {
      const dateTime = (key, value) => ({
        key,
        label: key,
        description: null,
        dataType: 'DateTime',
        section: 'Giving',
        component: null,
        helpUrl: null,
        value,
        checked: false,
        options: []
      });
      getConsoleModel.mockResolvedValue({
        canEdit: true,
        sections: [
          {
            name: 'Giving',
            settings: [
              dateTime('Gift_Transaction_Mirror_Start__c', null),
              dateTime('Opportunity_Mirror_Start__c', '2026-01-01T00:00:00.000Z')
            ]
          }
        ]
      });
      const element = build();
      await settle();

      const blank = (key) => element.shadowRoot.querySelector(`[data-blank="${key}"]`);
      expect(blank('Gift_Transaction_Mirror_Start__c').textContent.trim()).toBe(
        'c.Core_Settings_NotSet'
      );
      expect(blank('Opportunity_Mirror_Start__c')).toBeNull();
    });

    it('says what a blank text row means, keeps nothing, and fills in Company Information', async () => {
      const text = (key, defaultText, suggestedValue) => ({
        key,
        label: key,
        description: null,
        dataType: 'Text',
        section: 'Organization',
        component: null,
        helpUrl: null,
        value: '',
        checked: false,
        options: [],
        unsavedDefault: true,
        defaultText,
        suggestedValue
      });
      getConsoleModel.mockResolvedValue({
        canEdit: true,
        sections: [
          {
            name: 'Organization',
            settings: [
              text('Organization_Legal_Name__c', 'Not set', 'Barn Rescue Inc'),
              text('Error_Digest_Recipients__c', 'Everyone with the permission', null)
            ]
          }
        ]
      });
      const element = build();
      await settle();

      const input = (key) => element.shadowRoot.querySelector(`lightning-input[data-key="${key}"]`);
      expect(input('Organization_Legal_Name__c').placeholder).toBe('Not set');
      expect(input('Error_Digest_Recipients__c').placeholder).toBe('Everyone with the permission');
      expect(notes(element)).toEqual(['Organization_Legal_Name__c', 'Error_Digest_Recipients__c']);
      expect(keepButton(element, 'Organization_Legal_Name__c')).toBeNull();
      expect(
        element.shadowRoot.querySelector('[data-suggestion="Error_Digest_Recipients__c"]')
      ).toBeNull();

      element.shadowRoot
        .querySelector('lightning-button[data-suggest="Organization_Legal_Name__c"]')
        .click();
      await settle();

      expect(input('Organization_Legal_Name__c').value).toBe('Barn Rescue Inc');
      expect(saveSettings).not.toHaveBeenCalled();
      expect(saveBar(element).dirtyCount).toBe(1);
      expect(
        element.shadowRoot.querySelector('[data-suggestion="Organization_Legal_Name__c"]')
      ).toBeNull();
    });

    it('saves exactly the shown value through the normal save, then stops offering it', async () => {
      getConsoleModel.mockResolvedValue(defaultsModel(true));
      saveSettings.mockResolvedValue(defaultsModel(true, false));
      const element = build();
      await settle();

      keepButton(element, 'Coexistence_Mode__c').click();
      await settle();

      expect(saveSettings).toHaveBeenCalledTimes(1);
      expect(saveSettings).toHaveBeenCalledWith({ values: { Coexistence_Mode__c: 'Standalone' } });
      expect(element.shadowRoot.querySelector('p[role="status"]').textContent).toBe(
        'c.Core_Settings_SavedMessage'
      );
      expect(keepButton(element, 'Coexistence_Mode__c')).toBeNull();
      expect(notes(element)).toEqual(['Stale_Record_Years__c']);
      expect(getRecentChanges).toHaveBeenCalledTimes(2);
    });

    it('keeps a number default as the number shown', async () => {
      getConsoleModel.mockResolvedValue(defaultsModel(true));
      const element = build();
      await settle();

      keepButton(element, 'Stale_Record_Years__c').click();
      await settle();

      expect(saveSettings).toHaveBeenCalledWith({ values: { Stale_Record_Years__c: '5' } });
    });

    it('leaves other unsaved edits on the page and unsent', async () => {
      getConsoleModel.mockResolvedValue(defaultsModel(true));
      saveSettings.mockResolvedValue(defaultsModel(true, false));
      const element = build();
      await settle();

      const digest = element.shadowRoot.querySelector(
        'lightning-combobox[data-key="Error_Digest_Frequency__c"]'
      );
      digest.dispatchEvent(new CustomEvent('change', { detail: { value: 'NPSP' } }));
      await settle();
      keepButton(element, 'Coexistence_Mode__c').click();
      await settle();

      expect(saveSettings).toHaveBeenCalledWith({ values: { Coexistence_Mode__c: 'Standalone' } });
      expect(
        element.shadowRoot.querySelector('lightning-combobox[data-key="Error_Digest_Frequency__c"]')
          .value
      ).toBe('NPSP');
      expect(saveBar(element).dirtyCount).toBe(1);
    });

    it('hides the offer once Maria picks a value herself', async () => {
      getConsoleModel.mockResolvedValue(defaultsModel(true));
      const element = build();
      await settle();

      element.shadowRoot
        .querySelector('lightning-combobox[data-key="Coexistence_Mode__c"]')
        .dispatchEvent(new CustomEvent('change', { detail: { value: 'NPSP' } }));
      await settle();

      expect(keepButton(element, 'Coexistence_Mode__c')).toBeNull();
      expect(notes(element)).toEqual(['Stale_Record_Years__c']);
    });

    it('offers no keep for a default detection would replace, but still says it is not saved', async () => {
      const withDetection = defaultsModel(true);
      withDetection.sections[0].settings.push({
        ...withDetection.sections[0].settings[0],
        key: 'Household_Membership_Mode__c',
        label: 'How people belong to a household',
        value: 'Contact',
        options: [
          { label: 'One household per person', value: 'Contact' },
          { label: 'More than one household', value: 'Junction' }
        ],
        detectionMayChange: true
      });
      getConsoleModel.mockResolvedValue(withDetection);
      const element = build();
      await settle();

      expect(notes(element)).toContain('Household_Membership_Mode__c');
      expect(keepButton(element, 'Household_Membership_Mode__c')).toBeNull();
      expect(keepButton(element, 'Coexistence_Mode__c')).not.toBeNull();
    });

    it('says a default is not saved but offers David no button to keep it', async () => {
      getConsoleModel.mockResolvedValue(defaultsModel(false));
      const element = build();
      await settle();

      expect(notes(element)).toEqual(['Coexistence_Mode__c', 'Stale_Record_Years__c']);
      expect(element.shadowRoot.querySelectorAll('lightning-button[data-keep]')).toHaveLength(0);
      expect(saveSettings).not.toHaveBeenCalled();
    });

    const banner = (element) => element.shadowRoot.querySelector('[data-id="defaults-banner"]');

    it('marks each unsaved default with a badge and shows no section banner', async () => {
      getConsoleModel.mockResolvedValue(defaultsModel(true));
      const element = build();
      await settle();

      expect(banner(element)).toBeNull();
      expect(element.shadowRoot.querySelector('[data-id="keep-all"]')).toBeNull();
      const badge = element.shadowRoot.querySelector(
        '[data-default-note="Coexistence_Mode__c"] lightning-badge'
      );
      expect(badge.label).toBe('c.Core_Settings_DefaultBadge');
    });

    it('shows no banner for David either', async () => {
      getConsoleModel.mockResolvedValue(defaultsModel(false));
      const element = build();
      await settle();

      expect(banner(element)).toBeNull();
    });

    describe('Save All Defaults', () => {
      it('reads Save All Defaults with nothing changed and sends every keepable default', async () => {
        getConsoleModel.mockResolvedValue(defaultsModel(true));
        saveSettings.mockResolvedValue(defaultsModel(true, false));
        const element = build();
        await settle();

        expect(saveBar(element).saveLabel).toBe('c.Core_Settings_SaveAllDefaults');
        expect(saveBar(element).actionable).toBe(true);
        expect(saveBar(element).dirtyCount).toBe(0);
        expect(saveBar(element).message).toBe('c.Core_Settings_SaveAllDefaultsMany');

        clickSave(element);
        await settle();

        expect(saveSettings).toHaveBeenCalledTimes(1);
        expect(saveSettings).toHaveBeenCalledWith({
          values: { Coexistence_Mode__c: 'Standalone', Stale_Record_Years__c: '5' }
        });
      });

      it('leaves out a default detection may replace or that has its own text', async () => {
        const withExtras = defaultsModel(true);
        const base = withExtras.sections[0].settings[0];
        withExtras.sections[0].settings.push(
          {
            ...base,
            key: 'Household_Membership_Mode__c',
            value: 'Contact',
            detectionMayChange: true
          },
          { ...base, key: 'Other_Mode__c', defaultText: 'Shown from the org' }
        );
        getConsoleModel.mockResolvedValue(withExtras);
        saveSettings.mockResolvedValue(defaultsModel(true, false));
        const element = build();
        await settle();

        clickSave(element);
        await settle();

        expect(saveSettings).toHaveBeenCalledWith({
          values: { Coexistence_Mode__c: 'Standalone', Stale_Record_Years__c: '5' }
        });
      });

      it('reads Save once something is changed and sends the edit with the defaults in one save', async () => {
        getConsoleModel.mockResolvedValue(defaultsModel(true));
        saveSettings.mockResolvedValue(defaultsModel(true, false));
        const element = build();
        await settle();

        const input = element.shadowRoot.querySelector(
          'lightning-input[data-key="Stale_Record_Years__c"]'
        );
        input.value = '7';
        input.dispatchEvent(new CustomEvent('change'));
        await settle();

        expect(saveBar(element).saveLabel).toBe('c.Core_Kit_Save');
        expect(saveBar(element).actionable).toBe(false);
        expect(saveBar(element).dirtyCount).toBe(1);
        expect(saveBar(element).message).toBe('c.Core_Settings_UnsavedPlusDefaults');

        clickSave(element);
        await settle();

        expect(saveSettings).toHaveBeenCalledTimes(1);
        expect(saveSettings).toHaveBeenCalledWith({
          values: { Coexistence_Mode__c: 'Standalone', Stale_Record_Years__c: '7' }
        });
      });

      it('stays out of the way when there is nothing to keep', async () => {
        const allSaved = defaultsModel(true, false);
        allSaved.sections[0].settings.forEach((row) => {
          row.unsavedDefault = false;
        });
        getConsoleModel.mockResolvedValue(allSaved);
        const element = build();
        await settle();

        expect(saveBar(element).actionable).toBe(false);
        clickSave(element);
        await settle();
        expect(saveSettings).not.toHaveBeenCalled();
      });

      it('offers David no Save All Defaults', async () => {
        getConsoleModel.mockResolvedValue(defaultsModel(false));
        const element = build();
        await settle();

        expect(saveBar(element)).toBeNull();
      });
    });
  });

  describe('Section list groups', () => {
    // The server sends each section with the group and icon its rows name, already in order.
    const section = (name, navigationGroup, iconName) => ({
      name,
      navigationGroup,
      iconName,
      settings: []
    });

    it('groups sections by the group their rows name, puts the rest in More before System', async () => {
      getConsoleModel.mockResolvedValue({
        canEdit: true,
        sections: [
          section('General', 'Organization', 'utility:settings'),
          section('Import', 'Data', 'utility:upload'),
          section('Fundraising', 'Fundraising', 'utility:moneybag'),
          section('Kennels', null, null),
          section('Access', 'System', 'utility:lock'),
          section('Error Log', 'System', 'utility:warning')
        ]
      });
      const element = build();
      await settle();

      const groups = Array.from(
        element.shadowRoot.querySelectorAll('lightning-vertical-navigation-section')
      ).map((one) => one.label);
      expect(groups).toEqual([
        'c.Core_Settings_NavGroup_Organization',
        'c.Core_Settings_NavGroup_Data',
        'c.Core_Settings_NavGroup_Fundraising',
        'c.Core_Settings_NavGroup_More',
        'c.Core_Settings_NavGroup_System'
      ]);
      const items = Array.from(
        element.shadowRoot.querySelectorAll('lightning-vertical-navigation-item-icon')
      );
      expect(items.map((item) => item.name)).toEqual([
        'General',
        'Import',
        'Fundraising',
        'Kennels',
        'Access',
        'Error Log'
      ]);
      expect(items[3].iconName).toBe('utility:settings');
      expect(items[1].iconName).toBe('utility:upload');
    });

    it('lists Activities after Programs, with its pages under it', async () => {
      getConsoleModel.mockResolvedValue({
        canEdit: true,
        sections: [
          section('Programs', 'Programs', 'utility:education'),
          section('Events', 'Activities', 'utility:event'),
          section('Projects', 'Activities', 'utility:work_order_type'),
          section('Error Log', 'System', 'utility:warning')
        ]
      });
      const element = build();
      await settle();

      const groups = Array.from(
        element.shadowRoot.querySelectorAll('lightning-vertical-navigation-section')
      );
      expect(groups.map((one) => one.label)).toEqual([
        'c.Core_Settings_NavGroup_Programs',
        'c.Core_Settings_NavGroup_Activities',
        'c.Core_Settings_NavGroup_System'
      ]);
      const activities = Array.from(
        groups[1].querySelectorAll('lightning-vertical-navigation-item-icon')
      ).map((item) => item.name);
      expect(activities).toEqual(['Events', 'Projects']);
    });

    it('leaves out a group no section in this org names', async () => {
      getConsoleModel.mockResolvedValue({
        canEdit: true,
        sections: [
          section('Import', 'Data', 'utility:upload'),
          section('Rollups', 'Data', 'utility:summary'),
          section('Error Log', 'System', 'utility:warning')
        ]
      });
      const element = build();
      await settle();

      const groups = Array.from(
        element.shadowRoot.querySelectorAll('lightning-vertical-navigation-section')
      );
      expect(groups.map((one) => one.label)).toEqual([
        'c.Core_Settings_NavGroup_Data',
        'c.Core_Settings_NavGroup_System'
      ]);
      const dataItems = Array.from(
        groups[0].querySelectorAll('lightning-vertical-navigation-item-icon')
      ).map((item) => item.name);
      expect(dataItems).toEqual(['Import', 'Rollups']);
    });
  });

  describe('v1.0 usability', () => {
    it('offers a Section box for narrow screens that opens a section and focuses its heading', async () => {
      const element = build();
      await settle();

      const picker = element.shadowRoot.querySelector(
        'lightning-combobox[data-id="section-picker"]'
      );
      expect(picker.classList.contains('slds-hide_medium')).toBe(true);
      expect(picker.options.map((option) => option.value)).toContain('Giving');
      const focus = jest.spyOn(HTMLElement.prototype, 'focus');
      try {
        picker.dispatchEvent(new CustomEvent('change', { detail: { value: 'Giving' } }));
        await settle();
        expect(picker.value).toBe('Giving');
        expect(focus.mock.instances.some((node) => node.tagName === 'H2')).toBe(true);
      } finally {
        focus.mockRestore();
      }
    });

    it('says the save bar covers this section, and counts changes left in others', async () => {
      const element = build();
      await settle();

      const input = element.shadowRoot.querySelector('lightning-input');
      input.value = 'The {LastName} Household';
      input.dispatchEvent(new CustomEvent('change'));
      await settle();
      expect(saveBar(element).message).toBe('c.Core_Settings_UnsavedOneInSection');

      openSection('Giving');
      await settle();
      expect(saveBar(element).message).toBe('c.Core_Settings_UnsavedInSections');
    });

    it('marks a panel that saves on its own, and opens a tool on its own tab', async () => {
      getConsoleModel.mockResolvedValue({
        canEdit: true,
        sections: [
          {
            name: 'Error Log',
            settings: [
              {
                key: 'Error_Log_Page',
                label: 'Error Log',
                description: null,
                dataType: 'Component',
                section: 'Error Log',
                component: null,
                navigationTarget: 'Error_Log__c',
                navigationLabel: 'Error Log',
                helpUrl: null,
                value: null,
                checked: false,
                options: []
              }
            ]
          },
          ...householdsWithPanelModel().sections
        ]
      });
      const element = build();
      await settle();

      const button = element.shadowRoot.querySelector('lightning-button[data-target]');
      expect(button.dataset.target).toBe('Error_Log__c');
      expect(button.label).toBe('Open Error Log');
      expect(element.shadowRoot.querySelector('[data-saves-alone]')).toBeNull();

      openSection('Households');
      await settle();
      await settle();
      const cue = element.shadowRoot.querySelector('[data-saves-alone="Household_Naming_Preview"]');
      expect(cue.textContent).toContain('c.Core_Settings_SavesOnItsOwn');
    });
  });

  describe('saving through a deployment', () => {
    const realTimeout = global.setTimeout;

    beforeEach(() => {
      // The two second wait between questions runs at once here.
      jest.spyOn(global, 'setTimeout').mockImplementation((fn) => realTimeout(fn, 0));
    });

    afterEach(() => {
      global.setTimeout.mockRestore();
    });

    function status(element) {
      return element.shadowRoot.querySelector('p[role="status"]').textContent;
    }

    async function editAndSave(element) {
      const input = element.shadowRoot.querySelector('lightning-input');
      input.value = 'The {LastName} Household';
      input.dispatchEvent(new CustomEvent('change'));
      await settle();
      clickSave(element);
    }

    it('says Saving... until the deployment succeeds, then Saved', async () => {
      saveSettings.mockResolvedValue({ ...model(true), deploymentId: '0Af000000000001' });
      getSaveOutcome
        .mockResolvedValueOnce({ status: 'Pending' })
        .mockResolvedValueOnce({ status: 'Succeeded' });
      const element = build();
      await settle();

      await editAndSave(element);
      await settle();
      expect(status(element)).toBe('c.Core_Settings_SavingMessage');

      for (let i = 0; i < 6; i++) {
        // eslint-disable-next-line no-await-in-loop
        await settle();
      }
      expect(getSaveOutcome).toHaveBeenCalledWith({ deploymentId: '0Af000000000001' });
      expect(status(element)).toBe('c.Core_Settings_SavedMessage');
    });

    it('shows Salesforce reason and reloads the page when the deployment fails', async () => {
      saveSettings.mockResolvedValue({ ...model(true), deploymentId: '0Af000000000002' });
      getSaveOutcome.mockResolvedValue({ status: 'Failed', message: 'Turn on the Setup switch.' });
      const element = build();
      await settle();

      await editAndSave(element);
      for (let i = 0; i < 6; i++) {
        // eslint-disable-next-line no-await-in-loop
        await settle();
      }
      expect(status(element)).toBe('Turn on the Setup switch.');
      expect(getConsoleModel).toHaveBeenCalledTimes(2);
    });
  });

  // A riskier checkbox (its Setting Definition has a Turn On Confirmation): turning it on is
  // confirmed first with the words the server sends, and while it is on the row says who
  // turned it on and when, as the server recorded it. Every other checkbox turns on at once.
  describe('A checkbox that confirms turning on', () => {
    const RISKY = 'Risky_Setting__c';
    const PLAIN = 'Plain_Setting__c';

    function checkbox(key, checked, extra) {
      return {
        key,
        label: key,
        description: 'A checkbox.',
        dataType: 'Checkbox',
        section: 'Import',
        component: null,
        helpUrl: null,
        value: String(checked),
        checked,
        options: [],
        ...extra
      };
    }

    function riskyModel(checked, turnedOnNote) {
      return {
        canEdit: true,
        sections: [
          {
            name: 'Import',
            settings: [
              checkbox(RISKY, checked, {
                turnedOnNote,
                turnOnConfirmation: {
                  title: 'Turn It On?',
                  message: 'This is riskier.',
                  button: 'Turn On'
                }
              }),
              checkbox(PLAIN, false)
            ]
          }
        ]
      };
    }

    function box(element, key) {
      return element.shadowRoot.querySelector(`lightning-input[data-key="${key}"]`);
    }

    async function turnOn(element, key) {
      const found = box(element, key);
      found.checked = true;
      found.dispatchEvent(new CustomEvent('change'));
      await settle();
      return found;
    }

    beforeEach(() => {
      getConsoleModel.mockResolvedValue(riskyModel(false));
    });

    it('asks with the server words before turning it on and leaves it off when cancelled', async () => {
      BarnConfirmModal.open.mockResolvedValue(false);
      const element = build();
      await settle();

      const found = await turnOn(element, RISKY);

      expect(BarnConfirmModal.open).toHaveBeenCalledWith(
        expect.objectContaining({
          label: 'Turn It On?',
          message: 'This is riskier.',
          confirmLabel: 'Turn On'
        })
      );
      expect(found.checked).toBe(false);
      expect(saveBar(element).dirtyCount).toBe(0);
      expect(saveSettings).not.toHaveBeenCalled();
    });

    it('saves it once confirmed', async () => {
      BarnConfirmModal.open.mockResolvedValue(true);
      const element = build();
      await settle();

      await turnOn(element, RISKY);
      clickSave(element);
      await settle();

      expect(saveSettings).toHaveBeenCalledWith({
        values: { [RISKY]: true }
      });
    });

    it('turns another checkbox on without asking', async () => {
      const element = build();
      await settle();

      await turnOn(element, PLAIN);

      expect(BarnConfirmModal.open).not.toHaveBeenCalled();
      expect(saveBar(element).dirtyCount).toBe(1);
    });

    it('turns it off without asking', async () => {
      getConsoleModel.mockResolvedValue(
        riskyModel(true, 'Turned on by Maria on 11/23/2026, 9:00 AM.')
      );
      const element = build();
      await settle();

      const found = box(element, RISKY);
      found.checked = false;
      found.dispatchEvent(new CustomEvent('change'));
      await settle();

      expect(BarnConfirmModal.open).not.toHaveBeenCalled();
      expect(saveBar(element).dirtyCount).toBe(1);
    });

    it('says who turned it on and when while it is on', async () => {
      getConsoleModel.mockResolvedValue(
        riskyModel(true, 'Turned on by Maria on 11/23/2026, 9:00 AM.')
      );
      const element = build();
      await settle();

      const note = element.shadowRoot.querySelector(`[data-turned-on="${RISKY}"]`);
      expect(note.textContent).toContain('Turned on by Maria');
    });
  });

  describe('Help lines and rows shown only when', () => {
    const row = (name, dataType, extra = {}) => ({
      key: `${name}__c`,
      name,
      label: name,
      description: `About ${name}.`,
      dataType,
      component: null,
      helpUrl: null,
      value: null,
      checked: false,
      options: [],
      ...extra
    });
    const checkbox = (name, checked, extra = {}) =>
      row(name, 'Checkbox', { checked, value: String(checked), ...extra });

    function shownWhenModel() {
      return {
        canEdit: true,
        hiddenControllers: ['Portal_Enabled'],
        sections: [
          {
            name: 'Memberships',
            settings: [
              checkbox('Memberships_Reminders_Enabled', false, {
                helpLine: 'Emails members before their membership ends.'
              }),
              row('Memberships_Reminder_Days', 'Number', {
                value: '30',
                unsavedDefault: true,
                shownWhen: 'Memberships_Reminders_Enabled=true'
              }),
              row('Memberships_Grace_Days', 'Number', { value: '10', unsavedDefault: true })
            ]
          },
          {
            name: 'Projects',
            settings: [
              checkbox('Projects_Time_Tracking_Enabled', true),
              checkbox('Projects_PSA_Enabled', true, {
                shownWhen: 'Projects_Time_Tracking_Enabled=true'
              }),
              checkbox('Projects_Billing_Enabled', true, {
                shownWhen: 'Projects_PSA_Enabled=true'
              }),
              row('Projects_Invoice_Due_Days', 'Number', {
                value: '30',
                shownWhen: 'Projects_Billing_Enabled=true'
              })
            ]
          },
          {
            name: 'Payments',
            settings: [checkbox('Payments_Enabled', false)]
          },
          {
            name: 'Events',
            settings: [
              row('Events_Name_Format', 'Text', { value: 'Name' }),
              checkbox('Events_Online_Payments', false, { shownWhen: 'Payments_Enabled=true' }),
              row('Events_Survey_Template', 'Text', {
                value: 'Survey',
                shownWhen: 'Surveys_Not_Installed=true'
              }),
              row('Events_Portal_Note', 'Text', {
                value: 'Note',
                shownWhen: 'Portal_Enabled=true'
              })
            ]
          },
          {
            name: 'Portals',
            settings: [
              row('Portal_Code_Minutes', 'Number', {
                value: '15',
                shownWhen: 'Portal_Enabled=true'
              })
            ]
          }
        ]
      };
    }

    // Every row is known on the page by its DeveloperName, never by its settings field.
    const input = (element, name) =>
      element.shadowRoot.querySelector(`lightning-input[data-key="${name}"]`);
    const navNames = (element) =>
      Array.from(
        element.shadowRoot.querySelectorAll('lightning-vertical-navigation-item-icon')
      ).map((item) => item.name);

    async function tick(element, name, checked) {
      const box = input(element, name);
      box.checked = checked;
      box.dispatchEvent(new CustomEvent('change'));
      await settle();
    }

    beforeEach(() => {
      getConsoleModel.mockResolvedValue(shownWhenModel());
      saveSettings.mockResolvedValue(shownWhenModel());
    });

    it('shows the help line under the name and ties it to the control for screen readers', async () => {
      const element = build();
      await settle();

      const line = element.shadowRoot.querySelector(
        '[data-help-line="Memberships_Reminders_Enabled"]'
      );
      expect(line.textContent.trim()).toBe('Emails members before their membership ends.');
      const control = input(element, 'Memberships_Reminders_Enabled');
      expect(control.getAttribute('aria-describedby')).toBe(line.getAttribute('id'));
      const group = line.closest('div[role="group"]');
      expect(group.getAttribute('aria-describedby')).toBeNull();
      // The description stays behind the (i).
      expect(group.querySelector('c-barn-help').content).toBe(
        'About Memberships_Reminders_Enabled.'
      );
      // A row with no help line renders as before.
      const plain = input(element, 'Memberships_Grace_Days');
      expect(plain.closest('div[role="group"]').querySelector('[data-help-line]')).toBeNull();
      expect(plain.getAttribute('aria-describedby')).toBeNull();
      await expectAccessible(element);
    });

    it('tells a screen reader how many rows a switch showed or hid', async () => {
      const element = build();
      await settle();
      const shell = element.shadowRoot.querySelector('c-barn-page-shell');
      expect(shell.statusMessage).toBeUndefined();

      // Help text reads as its key in these tests.
      await tick(element, 'Memberships_Reminders_Enabled', true);
      expect(shell.statusMessage).toBe('c.Core_Settings_RowsShownOne');

      openSection('Projects');
      await settle();
      await tick(element, 'Projects_Time_Tracking_Enabled', false);
      expect(shell.statusMessage).toBe('c.Core_Settings_RowsHiddenMany');
    });

    it('names a hidden number that is out of range instead of sending it', async () => {
      const ranged = shownWhenModel();
      ranged.sections[0].settings[1].minValue = 1;
      ranged.sections[0].settings[1].maxValue = 365;
      ranged.sections[0].settings[0].label = 'Send renewal reminders';
      ranged.sections[0].settings[1].label = 'Days before renewal';
      getConsoleModel.mockResolvedValue(ranged);
      const element = build();
      await settle();
      await tick(element, 'Memberships_Reminders_Enabled', true);
      const days = input(element, 'Memberships_Reminder_Days');
      days.value = '900';
      days.dispatchEvent(new CustomEvent('change'));
      await settle();
      await tick(element, 'Memberships_Reminders_Enabled', false);

      clickSave(element);
      await settle();

      expect(saveSettings).not.toHaveBeenCalled();
      const message = element.shadowRoot.querySelector('p[role="status"][aria-live="polite"]');
      expect(message.textContent).toBe('c.Core_Settings_HiddenNumberOutOfRange');
      expect(message.className).toContain('slds-text-color_error');
    });

    it('reveals a row the moment its checkbox is ticked and hides it when unticked', async () => {
      const element = build();
      await settle();
      expect(input(element, 'Memberships_Reminder_Days')).toBeNull();

      await tick(element, 'Memberships_Reminders_Enabled', true);
      expect(input(element, 'Memberships_Reminder_Days')).not.toBeNull();

      await tick(element, 'Memberships_Reminders_Enabled', false);
      expect(input(element, 'Memberships_Reminder_Days')).toBeNull();
    });

    it('keeps an edit made before a row hid, and saves it', async () => {
      const element = build();
      await settle();
      await tick(element, 'Memberships_Reminders_Enabled', true);
      const days = input(element, 'Memberships_Reminder_Days');
      days.value = '45';
      days.dispatchEvent(new CustomEvent('change'));
      await settle();
      await tick(element, 'Memberships_Reminders_Enabled', false);
      expect(input(element, 'Memberships_Reminder_Days')).toBeNull();

      clickSave(element);
      await settle();

      expect(saveSettings).toHaveBeenCalledWith({
        values: {
          Memberships_Grace_Days: '10',
          Memberships_Reminders_Enabled: false,
          Memberships_Reminder_Days: '45'
        }
      });
    });

    it('saves only the defaults of the rows on screen with Save All Defaults', async () => {
      const element = build();
      await settle();
      expect(saveBar(element).saveLabel).toBe('c.Core_Settings_SaveAllDefaults');

      clickSave(element);
      await settle();

      // Reminder days has an unsaved default too, but its row is hidden.
      expect(saveSettings).toHaveBeenCalledWith({ values: { Memberships_Grace_Days: '10' } });
    });

    it('hides a whole chain when the first switch in it is turned off', async () => {
      const element = build();
      await settle();
      openSection('Projects');
      await settle();
      expect(input(element, 'Projects_Invoice_Due_Days')).not.toBeNull();

      await tick(element, 'Projects_Time_Tracking_Enabled', false);

      ['Projects_PSA_Enabled', 'Projects_Billing_Enabled', 'Projects_Invoice_Due_Days'].forEach(
        (name) => expect(input(element, name)).toBeNull()
      );
      expect(input(element, 'Projects_Time_Tracking_Enabled')).not.toBeNull();
    });

    it('follows a switch on another page, ignores one not installed, and hides for one hidden', async () => {
      const element = build();
      await settle();
      openSection('Events');
      await settle();
      expect(input(element, 'Events_Online_Payments')).toBeNull();
      // Not installed: the condition is ignored, so the row shows.
      expect(input(element, 'Events_Survey_Template')).not.toBeNull();
      // Installed but not on the page: the row it depends on is hidden, so it is too.
      expect(input(element, 'Events_Portal_Note')).toBeNull();

      openSection('Payments');
      await settle();
      await tick(element, 'Payments_Enabled', true);
      openSection('Events');
      await settle();

      expect(input(element, 'Events_Online_Payments')).not.toBeNull();
    });

    it('leaves out of the section list a page whose every row is hidden', async () => {
      const element = build();
      await settle();

      expect(navNames(element)).toEqual(['Memberships', 'Projects', 'Payments', 'Events']);
    });

    it('hands search its rows, marking the hidden ones with what they wait on', async () => {
      const element = build();
      await settle();
      const search = element.shadowRoot.querySelector('c-settings-search');
      const hiddenIds = () => search.rows.filter((hit) => hit.hidden).map((hit) => hit.id);
      expect(hiddenIds()).toEqual(
        expect.arrayContaining([
          'Memberships_Reminder_Days',
          'Events_Online_Payments',
          'Portal_Code_Minutes'
        ])
      );
      const days = search.rows.find((hit) => hit.id === 'Memberships_Reminder_Days');
      expect(days).toEqual(
        expect.objectContaining({
          section: 'Memberships',
          key: 'Memberships_Reminder_Days__c',
          waitsOn: 'c.Core_Settings_ShowsWhen'
        })
      );

      await tick(element, 'Memberships_Reminders_Enabled', true);
      expect(hiddenIds()).not.toContain('Memberships_Reminder_Days');
    });

    it('keeps rows of two modules that share a settings field apart, end to end', async () => {
      const shared = (name, section, extra) =>
        checkbox(name, false, { key: 'Reminders_Enabled__c', section, ...extra });
      const sharedModel = {
        canEdit: true,
        hiddenControllers: [],
        sections: [
          {
            name: 'Events',
            settings: [
              shared('Events_Reminders_Enabled', 'Events', {}),
              row('Events_Reminder_Lead_Days', 'Number', {
                value: '2',
                shownWhen: 'Events_Reminders_Enabled=true'
              })
            ]
          },
          {
            name: 'Governance Hub',
            settings: [
              checkbox('Governance_Hub_Enabled', false),
              shared('CorporateHub_Reminders_Enabled', 'Governance Hub', {
                shownWhen: 'Governance_Hub_Enabled=true'
              })
            ]
          }
        ]
      };
      getConsoleModel.mockResolvedValue(sharedModel);
      saveSettings.mockResolvedValue(sharedModel);
      const element = build();
      await settle();

      // Governance Hub is off, so its reminder switch hides; Events' own switch stays.
      expect(input(element, 'Events_Reminders_Enabled')).not.toBeNull();
      await tick(element, 'Events_Reminders_Enabled', true);
      expect(input(element, 'Events_Reminder_Lead_Days')).not.toBeNull();

      clickSave(element);
      await settle();
      // Sent by DeveloperName, so the server saves it to Events' group, not the hub's.
      expect(saveSettings).toHaveBeenCalledWith({ values: { Events_Reminders_Enabled: true } });
    });
  });

  describe('Messages and implicit defaults', () => {
    it('shows Saving in the body colour and only Saved in green', async () => {
      const realTimeout = global.setTimeout;
      // The two second wait between questions runs at once here.
      jest.spyOn(global, 'setTimeout').mockImplementation((fn) => realTimeout(fn, 0));
      getConsoleModel.mockResolvedValue(model(true));
      saveSettings.mockResolvedValue({ ...model(true), deploymentId: '0Af000000000001' });
      getSaveOutcome
        .mockResolvedValueOnce({ status: 'Pending' })
        .mockResolvedValueOnce({ status: 'Succeeded' });
      const element = build();
      await settle();
      const text = element.shadowRoot.querySelector('lightning-input[data-kind="Text"]');
      text.value = 'changed';
      text.dispatchEvent(new CustomEvent('change'));
      await settle();

      clickSave(element);
      await settle();
      const saving = element.shadowRoot.querySelector('p[aria-live="polite"]');
      expect(saving.textContent).toBe('c.Core_Settings_SavingMessage');
      expect(saving.className).not.toContain('slds-text-color_success');

      for (let i = 0; i < 6; i++) {
        // eslint-disable-next-line no-await-in-loop
        await settle();
      }
      const saved = element.shadowRoot.querySelector('p[aria-live="polite"]');
      expect(saved.textContent).toBe('c.Core_Settings_SavedMessage');
      expect(saved.className).toContain('slds-text-color_success');
      global.setTimeout.mockRestore();
    });

    it('never keeps in passing a default that detection still decides', async () => {
      const decided = {
        canEdit: true,
        sections: [
          {
            name: 'Households',
            settings: [
              {
                key: 'Household_Membership_Mode__c',
                name: 'Household_Membership_Mode',
                label: 'How people belong to a household',
                dataType: 'Picklist',
                value: 'Contact',
                options: [{ value: 'Contact', label: 'Simple' }],
                unsavedDefault: true,
                detectionMayChange: false,
                detectionDecides: true
              },
              {
                key: 'Household_Name_Pattern__c',
                name: 'Household_Name_Pattern',
                label: 'Household name pattern',
                dataType: 'Text',
                value: '{LastName} Household',
                unsavedDefault: true
              }
            ]
          }
        ]
      };
      getConsoleModel.mockResolvedValue(decided);
      saveSettings.mockResolvedValue(decided);
      const element = build();
      await settle();
      // The row still offers its own Keep This Setting: keeping it by hand is a real choice.
      expect(
        element.shadowRoot.querySelector('[data-keep="Household_Membership_Mode"]')
      ).not.toBeNull();

      clickSave(element);
      await settle();
      expect(saveSettings).toHaveBeenCalledWith({
        values: { Household_Name_Pattern: '{LastName} Household' }
      });
    });
  });
});

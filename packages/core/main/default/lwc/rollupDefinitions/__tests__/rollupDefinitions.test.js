import { createElement } from 'lwc';
import RollupDefinitions from 'c/rollupDefinitions';
import getPage from '@salesforce/apex/RollupController.getPage';
import recalculate from '@salesforce/apex/RollupController.recalculate';
import setSchedule from '@salesforce/apex/RollupController.setSchedule';
import setActive from '@salesforce/apex/RollupController.setActive';
import turnOnSwitchingOffDlrs from '@salesforce/apex/RollupController.turnOnSwitchingOffDlrs';
import restoreDefaults from '@salesforce/apex/RollupController.restoreDefaults';
import recalculateAll from '@salesforce/apex/RollupController.recalculateAll';
import estimateFullRun from '@salesforce/apex/RollupController.estimateFullRun';
import runTonight from '@salesforce/apex/RollupController.runTonight';
import deleteRollup from '@salesforce/apex/RollupController.deleteRollup';
import exportDefinitions from '@salesforce/apex/RollupDefinitionTransfer.exportDefinitions';
import importDefinitions from '@salesforce/apex/RollupDefinitionTransfer.importDefinitions';
import BarnConfirmModal from 'c/barnConfirmModal';
import { setHelpTextForTest } from 'c/barnHelpText';

setHelpTextForTest({
  Core_RollupEase_DeleteQuestion: 'Delete {0}? This cannot be undone.'
});

setHelpTextForTest({
  Core_Rollups_RecalculateStarted: 'Recalculation started.',
  Core_Rollups_ScheduleActive: 'Nightly recalculation is scheduled for {0}.',
  Core_Rollups_LargeParentHours: 'At most once every {0} hours.',
  Core_Rollups_LargeParentOneHour: 'At most once an hour.',
  Core_Rollups_NightlyEveryNight: 'Every record, every night.',
  Core_Rollups_NightlyWeekly: 'Every record on {0} nights.'
});

jest.mock(
  '@salesforce/apex/RollupDefinitionTransfer.exportDefinitions',
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  '@salesforce/apex/RollupDefinitionTransfer.importDefinitions',
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  '@salesforce/label/c.Rollups_RollupBuilder_ImportWillCreate',
  () => ({ default: 'New' }),
  {
    virtual: true
  }
);
jest.mock(
  '@salesforce/label/c.Rollups_RollupBuilder_ImportRefused',
  () => ({ default: 'Refused' }),
  {
    virtual: true
  }
);
jest.mock('@salesforce/label/c.Core_Import_ResultCreated', () => ({ default: 'Created' }), {
  virtual: true
});
jest.mock('@salesforce/label/c.Core_Format_Parenthetical', () => ({ default: '{0} ({1})' }), {
  virtual: true
});

jest.mock(
  '@salesforce/apex/RollupController.getPage',
  () => {
    const { createApexTestWireAdapter } = require('@salesforce/sfdx-lwc-jest');
    return { default: createApexTestWireAdapter(jest.fn()) };
  },
  { virtual: true }
);

jest.mock('@salesforce/apex/RollupController.recalculate', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/RollupController.recalculateAll', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/RollupController.setSchedule', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/RollupController.setActive', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock(
  '@salesforce/apex/RollupController.turnOnSwitchingOffDlrs',
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock('@salesforce/apex/RollupController.setMode', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/RollupController.restoreDefaults', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/RollupController.estimateFullRun', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/RollupController.runTonight', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/RollupController.deleteRollup', () => ({ default: jest.fn() }), {
  virtual: true
});
setHelpTextForTest({ Core_RollupBuilder_DeleteShipped: 'Switch it off instead.' });

const mockNavigate = jest.fn();
jest.mock(
  'lightning/navigation',
  () => {
    const Navigate = Symbol('Navigate');
    const NavigationMixin = (Base) =>
      class extends Base {
        [Navigate](...args) {
          mockNavigate(...args);
        }
      };
    NavigationMixin.Navigate = Navigate;
    return { NavigationMixin, CurrentPageReference: null, __esModule: true };
  },
  { virtual: true }
);

jest.mock('@salesforce/customPermission/Manage_BarnCRM_Settings', () => ({ default: true }), {
  virtual: true
});

setHelpTextForTest({
  Core_Rollups_FreshnessStale: 'Rollups have not been calculated in more than 36 hours.'
});

jest.mock(
  '@salesforce/label/c.Rollups_Rollups_CountsSeparatedBy',
  () => ({ default: 'separated by {0}' }),
  { virtual: true }
);

const ROLLUP = {
  recordId: 'a01000000000001AAA',
  name: 'Household total giving',
  description: 'Everything this household has given.',
  definitionKey: 'Household_Total_Giving',
  sourceObject: 'Gift__c',
  targetObject: 'Account',
  targetField: 'Total_Giving__c',
  relationshipPath: 'Household__c',
  aggregate: 'SUM',
  sourceField: 'Amount__c',
  mode: 'Both',
  fiscalYearAware: false,
  fiscalYearOffset: null,
  active: true,
  packageDefault: true,
  lastCalculated: '2026-09-08T02:00:00.000Z',
  filterJson: null,
  targetFilterJson: null
};

const PAGE = {
  canManage: true,
  scheduled: true,
  nextRunAt: '2026-09-09T02:00:00.000Z',
  nightlyTime: '10:00 PM',
  lastCalculated: '2026-09-08T02:00:00.000Z',
  stale: false,
  defaultMode: 'Both',
  modes: ['Real-time', 'Scheduled', 'Both'],
  modeOptions: [
    { value: 'Real-time', label: 'Instantly' },
    { value: 'Scheduled', label: 'Every night' },
    { value: 'Both', label: 'Instantly, and checked every night (recommended)' }
  ],
  rollups: [ROLLUP]
};

const EMPTY_PAGE = { ...PAGE, scheduled: false, lastCalculated: null, stale: true, rollups: [] };

function createComponent() {
  const element = createElement('c-rollup-definitions', { is: RollupDefinitions });
  document.body.appendChild(element);
  return element;
}

function flush() {
  return Promise.resolve().then(() => Promise.resolve());
}

describe('c-rollup-definitions', () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it('lists every rollup with what it counts and where it shows', async () => {
    const element = createComponent();
    getPage.emit(PAGE);
    await flush();

    const rows = element.shadowRoot.querySelectorAll('[data-id="rollup-row"]');
    expect(rows.length).toBe(1);
    expect(rows[0].textContent).toContain('Household total giving');
    expect(rows[0].textContent).toContain('SUM Amount__c on Gift__c');
    expect(rows[0].textContent).toContain('Account.Total_Giving__c');
  });

  it('names each calculation as the administrator reads it, with a text list separator', async () => {
    const programs = {
      ...ROLLUP,
      recordId: 'a01000000000002AAA',
      name: 'Contact programs',
      sourceObject: 'Program_Enrollment__c',
      targetObject: 'Contact',
      targetField: 'Programs__c',
      aggregate: 'TEXT_LIST_DISTINCT',
      aggregateLabel: 'Text list, each value once',
      delimiterLabel: 'Semicolon',
      sourceField: 'Program_Name__c'
    };
    const major = {
      ...ROLLUP,
      recordId: 'a01000000000003AAA',
      name: 'Has given a major gift',
      targetField: 'Major_Donor__c',
      aggregate: 'ANY',
      aggregateLabel: 'Any',
      delimiterLabel: null,
      sourceField: null
    };
    const element = createComponent();
    getPage.emit({ ...PAGE, rollups: [programs, major] });
    await flush();

    // Grouped by the object that shows the total: Account before Contact (U12).
    const rows = element.shadowRoot.querySelectorAll('[data-id="rollup-row"]');
    expect(rows[1].textContent).toContain(
      'Text list, each value once Program_Name__c on Program_Enrollment__c, separated by semicolon'
    );
    expect(rows[0].textContent).toContain('Any on Gift__c');
    expect(rows[0].textContent).not.toContain('separated by');
  });

  describe('Plain sentences, status, conflicts, search and groups', () => {
    const giving = {
      ...ROLLUP,
      sentence: 'Total of Amount from Gifts by Household, shown in Total Giving on each Account.',
      targetObjectLabel: 'Account',
      statusLevel: 'failed',
      status: '2 records could not be saved: see Needs Attention',
      conflicts: ['Writes the same field as Old total for the same records.']
    };
    const hours = {
      ...ROLLUP,
      recordId: 'a01000000000004AAA',
      name: 'Volunteer hours',
      description: null,
      targetObject: 'Contact',
      targetObjectLabel: 'Contact',
      targetField: 'Hours__c',
      sentence: 'Total of Hours from Volunteer Hours by Contact, shown in Hours on each Contact.',
      statusLevel: 'clear',
      status: 'Nothing waiting',
      conflicts: []
    };

    async function listed() {
      const element = createComponent();
      getPage.emit({ ...PAGE, rollups: [hours, giving] });
      await flush();
      return element;
    }

    it('describes each rollup in a sentence with its status and conflicts (U1, U6, U7)', async () => {
      const element = await listed();
      const sentences = [...element.shadowRoot.querySelectorAll('[data-id="sentence"]')];
      expect(sentences.map((node) => node.textContent)).toEqual([giving.sentence, hours.sentence]);
      const status = element.shadowRoot.querySelector('[data-id="status"] c-barn-status-badge');
      expect(status.label).toBe(giving.status);
      expect(status.status).toBe('error');
      const conflicts = element.shadowRoot.querySelectorAll('[data-id="conflict"]');
      expect(conflicts.length).toBe(1);
      expect(conflicts[0].message).toContain('Old total');
    });

    it('groups the rollups by the object that shows the total (U12)', async () => {
      const element = await listed();
      const groups = [...element.shadowRoot.querySelectorAll('[data-id="group-row"]')];
      expect(groups.map((node) => node.textContent.trim())).toEqual(['Account (1)', 'Contact (1)']);
    });

    it('finds rollups by any word of their sentence, and says when nothing matches (U12)', async () => {
      const element = await listed();
      const search = element.shadowRoot.querySelector('[data-id="search"]');
      search.dispatchEvent(new CustomEvent('change', { detail: { value: 'volunteer' } }));
      await flush();
      let rows = element.shadowRoot.querySelectorAll('[data-id="rollup-row"]');
      expect(rows.length).toBe(1);
      expect(rows[0].textContent).toContain('Volunteer hours');

      search.dispatchEvent(new CustomEvent('change', { detail: { value: 'TOTAL_GIVING__C' } }));
      await flush();
      rows = element.shadowRoot.querySelectorAll('[data-id="rollup-row"]');
      expect(rows.length).toBe(1);
      expect(rows[0].textContent).toContain('Household total giving');

      search.dispatchEvent(new CustomEvent('change', { detail: { value: 'nothing like it' } }));
      await flush();
      expect(element.shadowRoot.querySelectorAll('[data-id="rollup-row"]').length).toBe(0);
      expect(element.shadowRoot.querySelector('[data-id="no-matches"]')).not.toBeNull();
      expect(element.shadowRoot.querySelector('[data-id="empty-message"]')).toBeNull();
    });
  });

  it('offers the modes by the names an administrator reads, keeping the stored values', async () => {
    const element = createComponent();
    getPage.emit(PAGE);
    await flush();

    const combobox = element.shadowRoot.querySelector('lightning-combobox');
    expect(combobox.options).toEqual([
      { value: 'Real-time', label: 'Instantly' },
      { value: 'Scheduled', label: 'Every night' },
      { value: 'Both', label: 'Instantly, and checked every night (recommended)' }
    ]);
    expect(combobox.value).toBe('Both');
  });

  it('warns when the rollups have not run inside the freshness window', async () => {
    const element = createComponent();
    getPage.emit(EMPTY_PAGE);
    await flush();

    expect(element.shadowRoot.querySelector('[data-id="stale-warning"]')).not.toBeNull();
    expect(element.shadowRoot.querySelector('[data-id="never-calculated"]')).not.toBeNull();
    expect(element.shadowRoot.querySelector('[data-id="empty-message"]')).not.toBeNull();
  });

  it('recalculates one rollup and says so', async () => {
    recalculate.mockResolvedValue(PAGE);
    const element = createComponent();
    getPage.emit(PAGE);
    await flush();

    element.shadowRoot.querySelector(`lightning-button[data-id="${ROLLUP.recordId}"]`).click();
    await flush();

    expect(recalculate).toHaveBeenCalledWith({ definitionId: ROLLUP.recordId });
    expect(element.shadowRoot.querySelector('[data-id="notice-message"]').message).toContain(
      'Recalculation started.'
    );
  });

  it('says the hour the nightly run is scheduled for', async () => {
    const element = createComponent();
    getPage.emit(PAGE);
    await flush();

    expect(element.shadowRoot.querySelector('[data-id="schedule-message"]').textContent).toBe(
      'Nightly recalculation is scheduled for 10:00 PM.'
    );
  });

  it('says how often a large parent is recalculated, and nothing at 0', async () => {
    const element = createComponent();
    getPage.emit({ ...PAGE, largeParentHours: 1 });
    await flush();
    const message = () => element.shadowRoot.querySelector('[data-id="large-parent-message"]');
    expect(message().textContent).toBe('At most once an hour.');

    getPage.emit({ ...PAGE, largeParentHours: 4 });
    await flush();
    expect(message().textContent).toBe('At most once every 4 hours.');

    getPage.emit({ ...PAGE, largeParentHours: 0 });
    await flush();
    expect(message()).toBeNull();
  });

  it('says which night recalculates every record, only while scheduled', async () => {
    const element = createComponent();
    getPage.emit({ ...PAGE, fullRecalcDay: 'Sunday' });
    await flush();
    const message = () => element.shadowRoot.querySelector('[data-id="nightly-scope-message"]');
    expect(message().textContent).toBe('Every record on Sunday nights.');

    getPage.emit({ ...PAGE, fullRecalcDay: 'Every_Night' });
    await flush();
    expect(message().textContent).toBe('Every record, every night.');

    getPage.emit({ ...PAGE, scheduled: false, fullRecalcDay: 'Sunday' });
    await flush();
    expect(message()).toBeNull();
  });

  it('starts and stops the nightly recalculation', async () => {
    setSchedule.mockResolvedValue({ ...PAGE, scheduled: false });
    const element = createComponent();
    getPage.emit(PAGE);
    await flush();

    element.shadowRoot.querySelector('[data-id="schedule-button"]').click();
    await flush();

    expect(setSchedule).toHaveBeenCalledWith({ scheduled: false });
  });

  it('puts a refused switch back where it was', async () => {
    setActive.mockRejectedValue({ body: { message: 'You do not have permission.' } });
    const element = createComponent();
    getPage.emit(PAGE);
    await flush();

    const toggle = element.shadowRoot.querySelector(
      `lightning-input[data-id="${ROLLUP.recordId}"]`
    );
    toggle.checked = false;
    toggle.dispatchEvent(new CustomEvent('change'));
    await flush();

    expect(setActive).toHaveBeenCalledWith({ definitionId: ROLLUP.recordId, active: false });
    expect(toggle.checked).toBe(true);
    expect(element.shadowRoot.querySelector('[data-id="error-message"]').message).toContain(
      'You do not have permission.'
    );
  });

  describe('a field DLRS also fills', () => {
    const OFF_WITH_DLRS = {
      ...PAGE,
      rollups: [
        { ...ROLLUP, active: false, otherToolConflict: 'The DLRS rollup Giving also fills it.' }
      ]
    };

    async function switchOn() {
      const element = createComponent();
      getPage.emit(OFF_WITH_DLRS);
      await flush();
      const toggle = element.shadowRoot.querySelector(
        `lightning-input[data-id="${ROLLUP.recordId}"]`
      );
      toggle.checked = true;
      toggle.dispatchEvent(new CustomEvent('change'));
      await flush();
      await flush();
      return toggle;
    }

    it('turns on only after the admin says she will switch DLRS off', async () => {
      BarnConfirmModal.open = jest.fn().mockResolvedValue(true);
      turnOnSwitchingOffDlrs.mockResolvedValue(PAGE);

      await switchOn();

      expect(BarnConfirmModal.open).toHaveBeenCalledWith(
        expect.objectContaining({
          message: expect.stringContaining('The DLRS rollup Giving also fills it.')
        })
      );
      expect(turnOnSwitchingOffDlrs).toHaveBeenCalledWith({ definitionId: ROLLUP.recordId });
      expect(setActive).not.toHaveBeenCalled();
    });

    it('stays off when the admin says no', async () => {
      BarnConfirmModal.open = jest.fn().mockResolvedValue(false);

      const toggle = await switchOn();

      expect(turnOnSwitchingOffDlrs).not.toHaveBeenCalled();
      expect(setActive).not.toHaveBeenCalled();
      expect(toggle.checked).toBe(false);
    });
  });

  it('restores the shipped rollups', async () => {
    restoreDefaults.mockResolvedValue(PAGE);
    const element = createComponent();
    getPage.emit(EMPTY_PAGE);
    await flush();

    element.shadowRoot.querySelector('[data-id="restore-defaults"]').click();
    await flush();

    expect(restoreDefaults).toHaveBeenCalled();
  });

  it('links to the Rollup Builder from the settings page', async () => {
    const element = createComponent();
    getPage.emit({ ...PAGE, builderTabApiName: 'Rollup_Builder' });
    await flush();

    expect(element.shadowRoot.querySelector('[data-id="new-rollup"]')).toBeNull();
    element.shadowRoot.querySelector('[data-id="open-builder"]').click();

    expect(mockNavigate).toHaveBeenCalledWith({
      type: 'standard__navItemPage',
      attributes: { apiName: 'Rollup_Builder' }
    });
  });

  it('asks the Builder to open a new, edited or copied rollup', async () => {
    const element = createComponent();
    element.builder = true;
    getPage.emit({ ...PAGE, builderTabApiName: 'Rollup_Builder' });
    await flush();

    const events = [];
    ['new', 'edit', 'copy'].forEach((name) =>
      element.addEventListener(name, (event) => events.push([name, event.detail]))
    );
    expect(element.shadowRoot.querySelector('[data-id="open-builder"]')).toBeNull();
    element.shadowRoot.querySelector('[data-id="new-rollup"]').click();
    element.shadowRoot.querySelector('[data-action="edit"]').click();
    element.shadowRoot.querySelector('[data-action="copy"]').click();

    expect(events.map(([name]) => name)).toEqual(['new', 'edit', 'copy']);
    expect(events[1][1].recordId).toBe(ROLLUP.recordId);
    expect(events[2][1].recordId).toBe(ROLLUP.recordId);
  });

  it('says how many records and how long before Recalculate all, and starts on Start now', async () => {
    estimateFullRun.mockResolvedValue({
      summary: 'About 41,200 records, roughly 25 minutes.',
      workingHours: true
    });
    recalculateAll.mockResolvedValue(PAGE);
    const element = createComponent();
    getPage.emit(PAGE);
    await flush();

    element.shadowRoot.querySelector('[data-id="recalculate-all"]').click();
    await flush();

    expect(recalculateAll).not.toHaveBeenCalled();
    expect(element.shadowRoot.querySelector('[data-id="estimate-summary"]').textContent).toBe(
      'About 41,200 records, roughly 25 minutes.'
    );
    expect(element.shadowRoot.querySelector('[data-id="working-hours"]')).not.toBeNull();

    element.shadowRoot.querySelector('[data-id="start-now"]').click();
    await flush();

    expect(recalculateAll).toHaveBeenCalled();
    expect(element.shadowRoot.querySelector('[data-id="estimate"]')).toBeNull();
  });

  it('runs it tonight instead and says what will happen', async () => {
    estimateFullRun.mockResolvedValue({ summary: 'About 12 records.', workingHours: false });
    runTonight.mockResolvedValue('One recalculation is set for 2:00 AM tonight.');
    const element = createComponent();
    getPage.emit(PAGE);
    await flush();

    element.shadowRoot.querySelector('[data-id="recalculate-all"]').click();
    await flush();
    expect(element.shadowRoot.querySelector('[data-id="working-hours"]')).toBeNull();
    element.shadowRoot.querySelector('[data-id="run-tonight"]').click();
    await flush();

    expect(runTonight).toHaveBeenCalled();
    expect(recalculateAll).not.toHaveBeenCalled();
    expect(element.shadowRoot.querySelector('[data-id="notice-message"]').message).toBe(
      'One recalculation is set for 2:00 AM tonight.'
    );
  });

  describe('Delete', () => {
    const MINE = {
      ...ROLLUP,
      recordId: 'a01000000000002AAA',
      name: 'Gift count',
      packageDefault: false
    };

    async function builderWith(rollups) {
      const element = createComponent();
      element.builder = true;
      getPage.emit({ ...PAGE, rollups });
      await flush();
      return element;
    }

    const panel = (element) => element.shadowRoot.querySelector('[data-id="delete-panel"]');

    it('asks whether to keep the values, keeps them by default, then deletes (U11)', async () => {
      deleteRollup.mockResolvedValue({ ...PAGE, rollups: [] });
      const element = await builderWith([MINE]);
      expect(panel(element)).toBeNull();

      element.shadowRoot.querySelector('[data-action="delete"]').click();
      await flush();

      expect(panel(element)).not.toBeNull();
      expect(element.shadowRoot.querySelector('[data-id="delete-question"]').textContent).toBe(
        'Delete Gift count? This cannot be undone.'
      );
      const choice = element.shadowRoot.querySelector('[data-id="delete-choice"]');
      expect(choice.value).toBe('keep');
      expect(choice.options.map((option) => option.value)).toEqual(['keep', 'clear']);
      expect(deleteRollup).not.toHaveBeenCalled();

      element.shadowRoot.querySelector('[data-id="delete-confirm"]').click();
      await flush();

      expect(deleteRollup).toHaveBeenCalledWith({
        definitionId: MINE.recordId,
        clearValues: false
      });
      expect(panel(element)).toBeNull();
      expect(element.shadowRoot.querySelector('[data-id="notice-message"]')).not.toBeNull();
    });

    it('clears the values when the administrator chooses to (U11)', async () => {
      deleteRollup.mockResolvedValue({ ...PAGE, rollups: [] });
      const element = await builderWith([MINE]);

      element.shadowRoot.querySelector('[data-action="delete"]').click();
      await flush();
      element.shadowRoot
        .querySelector('[data-id="delete-choice"]')
        .dispatchEvent(new CustomEvent('change', { detail: { value: 'clear' } }));
      element.shadowRoot.querySelector('[data-id="delete-confirm"]').click();
      await flush();

      expect(deleteRollup).toHaveBeenCalledWith({
        definitionId: MINE.recordId,
        clearValues: true
      });
      expect(element.shadowRoot.querySelector('[data-id="notice-message"]').message).toBe(
        'c.Core_RollupEase_DeletedCleared'
      );
    });

    it('keeps the rollup when the administrator cancels', async () => {
      const element = await builderWith([MINE]);

      element.shadowRoot.querySelector('[data-action="delete"]').click();
      await flush();
      element.shadowRoot.querySelector('[data-id="delete-cancel"]').click();
      await flush();

      expect(panel(element)).toBeNull();
      expect(deleteRollup).not.toHaveBeenCalled();
    });

    it('refuses a shipped rollup with the reason and never asks the server', async () => {
      const element = await builderWith([ROLLUP]);

      element.shadowRoot.querySelector('[data-action="delete"]').click();
      await flush();

      expect(panel(element)).toBeNull();
      expect(deleteRollup).not.toHaveBeenCalled();
      expect(element.shadowRoot.querySelector('[data-id="error-message"]').message).toBe(
        'Switch it off instead.'
      );
    });
  });

  describe('Export and import', () => {
    const MINE = { ...ROLLUP, recordId: 'a01000000000002AAA', packageDefault: false };

    async function builderWith(rollups) {
      const element = createComponent();
      element.builder = true;
      getPage.emit({ ...PAGE, rollups });
      await flush();
      return element;
    }

    async function settle() {
      // FileReader finishes on a later task, not a microtask; a loaded CI runner can take more
      // than one short wait, so wait a few times.
      for (let i = 0; i < 5; i++) {
        // eslint-disable-next-line no-await-in-loop, @lwc/lwc/no-async-operation
        await new Promise((resolve) => setTimeout(resolve, 20));
        // eslint-disable-next-line no-await-in-loop
        await flush();
      }
    }

    it('offers a tick box on admin-made rollups only, and exports the ticked ones', async () => {
      const click = jest.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(() => {});
      exportDefinitions.mockResolvedValue('{"format":"BarnCRM rollups"}');
      const element = await builderWith([ROLLUP, MINE]);

      const boxes = element.shadowRoot.querySelectorAll('[data-action="select"]');
      expect(boxes).toHaveLength(1);
      boxes[0].checked = true;
      boxes[0].dispatchEvent(new CustomEvent('change'));
      element.shadowRoot.querySelector('[data-id="export"]').click();
      await flush();

      expect(exportDefinitions).toHaveBeenCalledWith({ definitionIds: [MINE.recordId] });
      expect(click).toHaveBeenCalled();
      click.mockRestore();
    });

    it('says what the file would do, then imports it and says what happened', async () => {
      importDefinitions
        .mockResolvedValueOnce([
          { definitionKey: 'Custom_1', name: 'Gift count', outcome: 'created' },
          { definitionKey: 'Custom_2', name: 'Pledges', outcome: 'refused', reason: 'No field.' }
        ])
        .mockResolvedValueOnce([
          { definitionKey: 'Custom_1', name: 'Gift count', outcome: 'created' },
          { definitionKey: 'Custom_2', name: 'Pledges', outcome: 'refused', reason: 'No field.' }
        ]);
      const element = await builderWith([MINE]);

      const input = element.shadowRoot.querySelector('[data-id="import-file"]');
      const file = new File(['{"format":"BarnCRM rollups"}'], 'rollups.json');
      input.dispatchEvent(new CustomEvent('change', { detail: { files: [file] } }));
      await settle();

      expect(importDefinitions).toHaveBeenCalledWith({
        fileText: '{"format":"BarnCRM rollups"}',
        save: false
      });
      const cells = [...element.shadowRoot.querySelectorAll('[data-id="import-row"] td')];
      expect(cells.map((cell) => cell.textContent)).toEqual(['New', 'Refused: No field.']);

      element.shadowRoot.querySelector('[data-id="apply-import"]').click();
      await settle();

      expect(importDefinitions).toHaveBeenLastCalledWith({
        fileText: '{"format":"BarnCRM rollups"}',
        save: true
      });
      expect(element.shadowRoot.querySelector('[data-id="import-row"] td').textContent).toBe(
        'Created'
      );
      expect(element.shadowRoot.querySelector('[data-id="apply-import"]')).toBeNull();
      expect(element.shadowRoot.querySelector('[data-id="notice-message"]')).not.toBeNull();
    });

    it('shows why a file is refused', async () => {
      importDefinitions.mockRejectedValue({ body: { message: 'Not a rollups file.' } });
      const element = await builderWith([MINE]);

      const input = element.shadowRoot.querySelector('[data-id="import-file"]');
      input.dispatchEvent(
        new CustomEvent('change', { detail: { files: [new File(['x'], 'x.json')] } })
      );
      await settle();

      expect(element.shadowRoot.querySelector('[data-id="error-message"]').message).toBe(
        'Not a rollups file.'
      );
      expect(element.shadowRoot.querySelector('[data-id="import"]')).toBeNull();
    });
  });
});

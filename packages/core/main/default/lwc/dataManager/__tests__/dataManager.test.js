// Test wire adapters are emitted to on purpose, which is how a wired component is driven from a test.
/* eslint-disable @lwc/lwc/no-unexpected-wire-adapter-usages */
import { createElement } from 'lwc';
import DataManager from 'c/dataManager';
import { expectAccessible } from 'barn/a11y';
import getMappings from '@salesforce/apex/DataManagerController.getMappings';
import BarnConfirmModal from 'c/barnConfirmModal';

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
    const { createTestWireAdapter } = require('@salesforce/wire-service-jest-util');
    return { NavigationMixin, CurrentPageReference: createTestWireAdapter(), __esModule: true };
  },
  { virtual: true }
);
jest.mock('@salesforce/customPermission/Manage_BarnCRM_Settings', () => ({ default: true }), {
  virtual: true
});
jest.mock('@salesforce/customPermission/Find_And_Export_Records', () => ({ default: true }), {
  virtual: true
});
jest.mock('@salesforce/customPermission/Bulk_Update_Records', () => ({ default: false }), {
  virtual: true
});
jest.mock('@salesforce/customPermission/Bulk_Delete_Records', () => ({ default: true }), {
  virtual: true
});
jest.mock(
  '@salesforce/apex/DataManagerController.getMappings',
  () => {
    const { createApexTestWireAdapter } = require('@salesforce/sfdx-lwc-jest');
    return { default: createApexTestWireAdapter(jest.fn()) };
  },
  { virtual: true }
);
jest.mock(
  '@salesforce/apex/DataManagerController.findToolStateKey',
  () => {
    const { createApexTestWireAdapter } = require('@salesforce/sfdx-lwc-jest');
    return { default: createApexTestWireAdapter(jest.fn()) };
  },
  { virtual: true }
);
jest.mock(
  '@salesforce/apex/DataManagerController.orgOptimizerInstalled',
  () => {
    const { createApexTestWireAdapter } = require('@salesforce/sfdx-lwc-jest');
    return { default: createApexTestWireAdapter(jest.fn()) };
  },
  { virtual: true }
);
jest.mock(
  '@salesforce/apex/DataManagerController.panelStateKey',
  () => {
    const { createApexTestWireAdapter } = require('@salesforce/sfdx-lwc-jest');
    return { default: createApexTestWireAdapter(jest.fn()) };
  },
  { virtual: true }
);
jest.mock('@salesforce/apex/DataManagerController.getToolLinks', () => ({ default: jest.fn() }), {
  virtual: true
});
import findToolStateKey from '@salesforce/apex/DataManagerController.findToolStateKey';
import orgOptimizerInstalled from '@salesforce/apex/DataManagerController.orgOptimizerInstalled';
import panelStateKey from '@salesforce/apex/DataManagerController.panelStateKey';
import getToolLinks from '@salesforce/apex/DataManagerController.getToolLinks';
import { CurrentPageReference } from 'lightning/navigation';

/** The tools the server lists for an administrator, as ToolLinkProvider rows. */
function link(name, iconName) {
  return {
    name,
    label: `c.Core_DataManager_${name}Title`,
    description: `The ${name} tool.`,
    iconName,
    groupName: 'findChange',
    tabName: 'Archive_And_Backup',
    panel: name
  };
}
const BACKUP_LINK = {
  ...link('backup', 'standard:database'),
  label: 'c.Core_DataManager_BackupTitle'
};
const ARCHIVE_LINK = link('archive', 'standard:shipment');
const ARCHIVED_LINK = link('archived', 'standard:record_lookup');

// eslint-disable-next-line @lwc/lwc/no-async-operation
const flush = () => new Promise((resolve) => setTimeout(resolve, 0));

function one(element, id) {
  return element.shadowRoot.querySelector(`[data-id="${id}"]`);
}

function tiles(element, id = 'tools') {
  return one(element, id).groups.flatMap((group) => group.tiles);
}

function select(element, name) {
  one(element, 'tools').dispatchEvent(new CustomEvent('select', { detail: { name } }));
}

async function render(optimizerInstalled = true, links = [BACKUP_LINK, ARCHIVE_LINK]) {
  getToolLinks.mockResolvedValue(links);
  const element = createElement('c-data-manager', { is: DataManager });
  document.body.appendChild(element);
  orgOptimizerInstalled.emit(optimizerInstalled);
  await flush();
  return element;
}

describe('c-data-manager', () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it('shows the page name in its shell, on its tab, and leads with the purpose', async () => {
    const element = await render();

    const shell = one(element, 'shell');
    expect(shell.titleHidden).toBe(false);
    expect(shell.title).toBe('c.Core_DataManager_Title');
    expect(shell.purpose).toBe('c.Core_DataManager_Intro');
    expect(shell.iconName).toBeUndefined();
    await expectAccessible(element);
  });

  it('keeps the longer help in About This Tool, remembered per browser', async () => {
    const element = await render();

    expect(one(element, 'shell').helpStorageKey).toBe('dataManager');
    const help = one(element, 'help').textContent;
    expect(help).toContain('c.Core_DataManager_HelpChange');
    expect(help).toContain('c.Core_DataManager_HelpDelete');
  });

  it('groups the tiles, with Delete Many Records last and alone under Careful', async () => {
    const element = await render();

    const groups = one(element, 'tools').groups;
    expect(groups.map((group) => group.label)).toEqual([
      'c.Core_DataManager_GroupBringIn',
      'c.Core_DataManager_GroupFindChange',
      'c.Core_DataManager_GroupCheck',
      'c.Core_DataManager_GroupCareful'
    ]);
    expect(groups[3].tiles.map((tile) => tile.name)).toEqual(['delete']);
    tiles(element).forEach((tile) => {
      expect(tile.iconName).toMatch(/^(standard|custom):\w+$/);
      expect(tile.description).toBeTruthy();
    });
    // A tile that opens a tab carries that tab's icon (c/barnIcons).
    const icons = Object.fromEntries(tiles(element).map((tile) => [tile.name, tile.iconName]));
    expect(icons).toEqual(
      expect.objectContaining({
        import: 'custom:custom18',
        files: 'standard:file',
        backup: 'standard:database',
        find: 'custom:custom39',
        optimizer: 'custom:custom94',
        duplicates: 'custom:custom90'
      })
    );
  });

  it('shows a tile for each tool the person may use', async () => {
    const element = await render();

    // Bulk Update Records is off in this test, so there is no Update Many Records tile.
    expect(tiles(element).map((tile) => tile.name)).toEqual([
      'import',
      'files',
      'maps',
      'find',
      'grid',
      'backup',
      'archive',
      'optimizer',
      'duplicates',
      'delete'
    ]);
    const titles = Object.fromEntries(tiles(element).map((tile) => [tile.name, tile.label]));
    expect(titles.find).toBe('c.Core_Find_Title');
    expect(titles.duplicates).toBe('c.Core_DuplicateMatching_Title');
    expect(titles.backup).toBe('c.Core_DataManager_BackupTitle');
  });

  it('shows the tools the server lists, and opens the tab each lives on, on its panel', async () => {
    const element = await render(true, [BACKUP_LINK, ARCHIVE_LINK, ARCHIVED_LINK]);
    expect(tiles(element).map((tile) => tile.name)).toContain('archived');
    panelStateKey.emit('c__panel');
    select(element, 'archived');
    await flush();
    expect(mockNavigate).toHaveBeenLastCalledWith({
      type: 'standard__navItemPage',
      attributes: { apiName: 'Archive_And_Backup' },
      state: { c__panel: 'archived' }
    });
    expect(one(element, 'panel')).toBeNull();
    expect(element.shadowRoot.querySelector('c-archived-records')).toBeNull();
  });

  it('shows only Core tools when the server lists none, or cannot list them', async () => {
    let element = await render(true, []);
    let names = tiles(element).map((tile) => tile.name);
    expect(names).not.toContain('backup');
    expect(names).toContain('find');
    document.body.removeChild(element);

    getToolLinks.mockRejectedValue(new Error('No access'));
    element = createElement('c-data-manager', { is: DataManager });
    document.body.appendChild(element);
    orgOptimizerInstalled.emit(true);
    await flush();
    names = tiles(element).map((tile) => tile.name);
    expect(names).not.toContain('backup');
    expect(names).toContain('find');
  });

  it('opens the panel a link names in the page state, by the namespaced key', async () => {
    const element = await render();
    CurrentPageReference.emit({ state: { c__panel: 'files' } });
    await flush();
    expect(one(element, 'panel')).toBeNull();
    panelStateKey.emit('c__panel');
    await flush();
    expect(one(element, 'panel').querySelector('c-files-import')).not.toBeNull();
  });

  it('leaves a panel that lives on another tab to that tab', async () => {
    const element = await render();
    panelStateKey.emit('c__panel');
    CurrentPageReference.emit({ state: { c__panel: 'archived' } });
    await flush();
    expect(one(element, 'panel')).toBeNull();
    expect(one(element, 'tools')).not.toBeNull();
  });

  it('ignores a page state naming no panel', async () => {
    const element = await render();
    panelStateKey.emit('c__panel');
    CurrentPageReference.emit({ state: { c__panel: 'nothing' } });
    await flush();
    expect(one(element, 'tools')).not.toBeNull();
  });

  it('leaves the Org Optimizer tile out until the Org Optimizer module is installed', async () => {
    const element = await render(false);

    expect(tiles(element).map((tile) => tile.name)).not.toContain('optimizer');
    expect(tiles(element).map((tile) => tile.name)).toContain('duplicates');
  });

  it('opens Backup Sets on the Archive and Backup tab', async () => {
    const element = await render();
    panelStateKey.emit('c__panel');
    select(element, 'backup');
    await flush();
    expect(mockNavigate).toHaveBeenLastCalledWith({
      type: 'standard__navItemPage',
      attributes: { apiName: 'Archive_And_Backup' },
      state: { c__panel: 'backup' }
    });
    expect(one(element, 'tools')).not.toBeNull();
  });

  it('opens Import Files on this page, with a way back to the hub', async () => {
    const element = await render();
    select(element, 'files');
    await flush();
    expect(mockNavigate).not.toHaveBeenCalled();
    expect(one(element, 'tools')).toBeNull();
    expect(one(element, 'panel').querySelector('c-files-import')).not.toBeNull();
    expect(one(element, 'panel').querySelector('c-saved-maps')).toBeNull();

    one(element, 'back').click();
    await flush();
    expect(one(element, 'panel')).toBeNull();
    expect(one(element, 'tools')).not.toBeNull();
  });

  it('opens Maps on this page', async () => {
    const element = await render();
    select(element, 'maps');
    await flush();
    expect(mockNavigate).not.toHaveBeenCalled();
    expect(one(element, 'panel').querySelector('c-saved-maps')).not.toBeNull();
  });

  it('opens Duplicate Matching from its tile', async () => {
    const element = await render();
    select(element, 'duplicates');
    await flush();
    expect(mockNavigate).toHaveBeenLastCalledWith({
      type: 'standard__navItemPage',
      attributes: { apiName: 'Duplicate_Matching' }
    });
  });

  it('lists the tasks that match what is typed, and opens the tool of the one chosen', async () => {
    const element = await render();
    const input = one(element, 'task-input');
    expect(input.label).toBe('c.Core_DataManager_TaskSearch');
    expect(input.placeholder).toBe('c.Core_DataManager_TaskSearchPlaceholder');
    expect(one(element, 'task-none')).toBeNull();

    input.value = 'merge two households';
    input.dispatchEvent(new CustomEvent('change'));
    await flush();
    const results = element.shadowRoot.querySelectorAll('[data-id="task-result"]');
    expect(results[0].textContent).toContain('Merge two households');
    expect(results[0].dataset.tool).toBe('duplicates');
    results[0].click();
    await flush();
    expect(mockNavigate).toHaveBeenLastCalledWith({
      type: 'standard__navItemPage',
      attributes: { apiName: 'Duplicate_Matching' }
    });
  });

  it('leaves out tasks for tools the person may not use, and says when nothing matches', async () => {
    const element = await render();
    const input = one(element, 'task-input');

    // Bulk Update Records is off in this test, so Super Transformer's tasks are not offered.
    input.value = 'fix capital letters in names';
    input.dispatchEvent(new CustomEvent('change'));
    await flush();
    const tools = Array.from(element.shadowRoot.querySelectorAll('[data-id="task-result"]')).map(
      (result) => result.dataset.tool
    );
    expect(tools).not.toContain('update');

    input.value = 'zebra';
    input.dispatchEvent(new CustomEvent('change'));
    await flush();
    expect(element.shadowRoot.querySelectorAll('[data-id="task-result"]')).toHaveLength(0);
    expect(one(element, 'task-none').textContent).toContain('c.Core_DataManager_TaskSearchNone');
  });

  it('asks before a delete task opens Find, as the tile does', async () => {
    BarnConfirmModal.open.mockResolvedValueOnce(false);
    const element = await render();
    const input = one(element, 'task-input');
    input.value = 'delete test records';
    input.dispatchEvent(new CustomEvent('change'));
    await flush();
    element.shadowRoot.querySelector('[data-id="task-result"][data-tool="delete"]').click();
    await flush();
    expect(BarnConfirmModal.open).toHaveBeenCalled();
    expect(mockNavigate).not.toHaveBeenCalled();
  });

  it('has no Open buttons and no warning bar: the warning lives in the confirm box', async () => {
    const element = await render();

    expect(element.shadowRoot.querySelector('lightning-button[data-tab]')).toBeNull();
    expect(element.shadowRoot.querySelector('.slds-theme_warning')).toBeNull();
    expect(element.shadowRoot.textContent).not.toContain('c.Core_DataManager_DeleteWarning');
  });

  it('asks before opening the delete tool, and opens Find only on Continue', async () => {
    const element = await render();
    // The key comes from Apex with the namespace's prefix; a made-up one proves it is used as is.
    findToolStateKey.emit('ns__tool');
    BarnConfirmModal.open.mockResolvedValueOnce(true);

    select(element, 'delete');
    await flush();

    expect(BarnConfirmModal.open).toHaveBeenCalledTimes(1);
    expect(BarnConfirmModal.open.mock.calls[0][0]).toEqual({
      size: 'small',
      label: 'c.Core_DataManager_DeleteTitle',
      message: 'c.Core_DataManager_DeleteWarning',
      confirmLabel: 'c.Core_DataManager_DeleteContinue',
      cancelLabel: 'c.Core_CmdtManager_CancelButton',
      confirmVariant: 'destructive'
    });
    expect(mockNavigate).toHaveBeenCalledWith({
      type: 'standard__navItemPage',
      attributes: { apiName: 'Find' },
      state: { ns__tool: 'delete' }
    });
  });

  it('does nothing when the delete box is cancelled or closed', async () => {
    const element = await render();

    BarnConfirmModal.open.mockResolvedValueOnce(false);
    select(element, 'delete');
    await flush();
    BarnConfirmModal.open.mockResolvedValueOnce(undefined);
    select(element, 'delete');
    await flush();

    expect(BarnConfirmModal.open).toHaveBeenCalledTimes(2);
    expect(mockNavigate).not.toHaveBeenCalled();
  });

  it('opens Find from its tile without asking', async () => {
    const element = await render();

    select(element, 'find');
    await flush();

    expect(BarnConfirmModal.open).not.toHaveBeenCalled();
    expect(mockNavigate).toHaveBeenLastCalledWith({
      type: 'standard__navItemPage',
      attributes: { apiName: 'Find' }
    });
  });

  it('opens the Grid view of the Find tab from its tile', async () => {
    const element = await render();
    findToolStateKey.emit('ns__tool');

    select(element, 'grid');
    await flush();

    expect(mockNavigate).toHaveBeenLastCalledWith({
      type: 'standard__navItemPage',
      attributes: { apiName: 'Find' },
      state: { ns__view: 'grid' }
    });
  });

  it('opens Super Transformer, with no Find note, from the Update Many Records tile', async () => {
    const element = await render();
    findToolStateKey.emit('ns__tool');

    select(element, 'update');
    await flush();

    expect(BarnConfirmModal.open).not.toHaveBeenCalled();
    expect(mockNavigate).toHaveBeenLastCalledWith({
      type: 'standard__navItemPage',
      attributes: { apiName: 'Bulk_Update' }
    });
  });

  it('opens the tool tab by its API name, and ignores a name it does not know', async () => {
    const element = await render();

    select(element, 'import');
    await flush();
    expect(mockNavigate).toHaveBeenLastCalledWith({
      type: 'standard__navItemPage',
      attributes: { apiName: 'Import' }
    });

    select(element, 'optimizer');
    await flush();
    expect(mockNavigate.mock.calls[1][0].attributes.apiName).toBe('Data_Hygiene');

    select(element, 'nothing');
    await flush();
    expect(mockNavigate).toHaveBeenCalledTimes(2);
  });

  it('says in one line what an import template is, with Learn More', async () => {
    const element = await render();
    expect(one(element, 'mappings-intro').textContent).toBe('c.Core_DataManager_MappingsIntro');
    expect(one(element, 'mappings-help').learnMoreUrl).toMatch(/admin-guide\/data-manager\.md$/);
  });

  it('capitalizes every word of each Data Manager title and calls templates templates', () => {
    // The labels file itself: Jest resolves a label to its name, so read the shipped values.
    // Jest runs from the repository root (jest.config.js).
    const fs = require('fs');
    const xml = fs.readFileSync(
      'packages/core/main/default/labels/DataManager.labels-meta.xml',
      'utf8'
    );
    const values = {};
    for (const match of xml.matchAll(
      /<fullName>(\w+)<\/fullName>[\s\S]*?<value>([\s\S]*?)<\/value>/g
    )) {
      values[match[1]] = match[2];
    }
    const small = new Set(['a', 'an', 'and', 'or', 'the', 'of', 'to', 'in', 'for', 'on']);
    const titles = [
      'Title',
      'GroupBringIn',
      'GroupFindChange',
      'GroupCheck',
      'GroupCareful',
      'TaskSearch',
      'DeleteTitle',
      'MappingsHeading',
      'MappingsEmpty',
      'CreateTemplate',
      'SalesforceHeading',
      'WeeklyExport',
      'RecycleBin',
      'DataImportWizard'
    ];
    titles.forEach((key) => {
      const words = values[`Core_DataManager_${key}`].split(' ');
      words.forEach((word, index) => {
        if (index > 0 && small.has(word)) {
          return;
        }
        expect(`${key}: ${word[0]}`).toBe(`${key}: ${word[0].toUpperCase()}`);
      });
    });
    expect(values.Core_DataManager_MappingsHeading).toBe('Import Templates');
    Object.entries(values).forEach(([name, value]) =>
      expect(`${name}: ${/mapping/i.test(value)}`).toBe(`${name}: false`)
    );
  });

  it('keeps each tile line to 12 words or fewer', () => {
    const fs = require('fs');
    // The tile lines are help text: Core's help catalog holds them.
    const { texts } = JSON.parse(
      fs.readFileSync('packages/core/main/default/staticresources/BarnHelp_Core.json', 'utf8')
    );
    const lines = [
      'ImportText',
      'FindText',
      'UpdateText',
      'DeleteText',
      'OptimizerText',
      'DuplicatesText',
      'WeeklyExportText',
      'RecycleBinText',
      'DataImportWizardText'
    ];
    lines.forEach((key) => {
      const line = texts[`Core_DataManager_${key}`];
      expect(`${key}: ${line.split(' ').length <= 12}`).toBe(`${key}: true`);
    });
  });

  it('lists the import templates with what the server says each loads, never an API name', async () => {
    const element = await render();
    getMappings.emit([
      { id: 'a01', name: 'Generic contact list', isRecurring: false },
      {
        id: 'a02',
        name: 'Program sessions',
        targetObject: 'Session__c',
        loads: 'Sessions',
        isRecurring: true,
        sourceName: 'Monthly export',
        lastImportDate: '2026-10-01'
      },
      { id: 'a03', name: 'Gift list', loads: 'Gifts', isRecurring: false }
    ]);
    await flush();

    const table = one(element, 'mappings');
    expect(table.data).toHaveLength(3);
    expect(table.data.map((row) => row.loads)).toEqual([
      'c.Core_DataManager_LoadsPeople',
      'Sessions',
      'Gifts'
    ]);
    expect(one(element, 'mappings-empty')).toBeNull();
  });

  it('shows the unexpected-error label, not raw text, when the error has no message', async () => {
    const element = await render();
    getMappings.error({});
    await flush();
    expect(one(element, 'mappings-error').message).toBe('c.Core_UnexpectedError');
    expect(one(element, 'mappings-error').variant).toBe('error');
  });

  it('shows an empty state that opens Import, and a templates error', async () => {
    const element = await render();
    getMappings.emit([]);
    await flush();

    const empty = one(element, 'mappings-empty');
    expect(empty.illustration).toBe('no-data');
    expect(empty.heading).toBe('c.Core_DataManager_MappingsEmpty');
    expect(empty.message).toBe('c.Core_DataManager_MappingsEmptyHint');
    one(element, 'create-template').click();
    await flush();
    expect(mockNavigate).toHaveBeenLastCalledWith({
      type: 'standard__navItemPage',
      attributes: { apiName: 'Import' }
    });

    getMappings.error({ message: 'No access' });
    await flush();
    expect(one(element, 'mappings-error')).not.toBeNull();
  });

  it("includes the job history and Salesforce's own tools as new-tab tiles", async () => {
    const element = await render();

    expect(element.shadowRoot.querySelector('c-data-job-history')).not.toBeNull();
    const salesforce = one(element, 'salesforce-tools');
    expect(salesforce.groups[0].label).toBe('c.Core_DataManager_SalesforceHeading');
    const links = tiles(element, 'salesforce-tools');
    expect(links.map((tile) => tile.name)).toEqual(['export', 'recycle', 'wizard']);
    links.forEach((tile) => {
      expect(tile.newTab).toBe(true);
      expect(tile.href).toMatch(/^\/lightning\//);
    });
  });
});

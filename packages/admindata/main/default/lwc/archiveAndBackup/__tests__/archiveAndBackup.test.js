// Test wire adapters are emitted to on purpose, which is how a wired component is driven from a test.
/* eslint-disable @lwc/lwc/no-unexpected-wire-adapter-usages */
import { createElement } from 'lwc';
import ArchiveAndBackup from 'c/archiveAndBackup';
import { expectAccessible } from 'barn/a11y';
import canViewArchive from '@salesforce/apex/ArchiveController.canViewArchive';
import { CurrentPageReference } from 'lightning/navigation';

// An administrator with Find and Export Records and Bulk Delete Records.
jest.mock('@salesforce/customPermission/Manage_BarnCRM_Settings', () => ({ default: true }), {
  virtual: true
});
jest.mock('@salesforce/customPermission/Record_Finder_And_Export', () => ({ default: true }), {
  virtual: true
});
jest.mock('@salesforce/customPermission/Bulk_Delete_Records', () => ({ default: true }), {
  virtual: true
});
jest.mock('@salesforce/customPermission/Manage_Archive', () => ({ default: false }), {
  virtual: true
});
jest.mock(
  '@salesforce/apex/ArchiveController.canViewArchive',
  () => {
    const { createApexTestWireAdapter } = require('@salesforce/sfdx-lwc-jest');
    return { default: createApexTestWireAdapter(jest.fn()) };
  },
  { virtual: true }
);

// eslint-disable-next-line @lwc/lwc/no-async-operation
const flush = () => new Promise((resolve) => setTimeout(resolve, 0));

function tabValues(element) {
  return Array.from(element.shadowRoot.querySelectorAll('lightning-tab')).map((tab) => tab.value);
}

async function render(viewable = true) {
  const element = createElement('c-archive-and-backup', { is: ArchiveAndBackup });
  document.body.appendChild(element);
  canViewArchive.emit(viewable);
  await flush();
  return element;
}

describe('c-archive-and-backup for an administrator', () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it('shows the page name in its shell and opens on Backup Sets', async () => {
    const element = await render();

    const shell = element.shadowRoot.querySelector('c-barn-page-shell');
    expect(shell.title).toBe('c.Core_ArchiveAndBackup_Title');
    expect(shell.purpose).toBe('c.Core_ArchiveAndBackup_Intro');
    expect(tabValues(element)).toEqual(['backup', 'archive', 'archived']);
    expect(element.shadowRoot.querySelector('lightning-tabset').activeTabValue).toBe('backup');
    expect(element.shadowRoot.querySelector('c-backup-sets')).not.toBeNull();
    expect(element.shadowRoot.querySelector('c-archive-rules')).toBeNull();
    expect(element.shadowRoot.querySelector('c-archived-records')).toBeNull();
    await expectAccessible(element);
  });

  it('leaves Archived Records out without the big object grant', async () => {
    const element = await render(false);

    expect(tabValues(element)).toEqual(['backup', 'archive']);
    expect(element.shadowRoot.querySelector('[data-id="no-access"]')).toBeNull();
  });

  it('opens the area a link names in the page state', async () => {
    const element = await render();
    CurrentPageReference.emit({ state: { c__panel: 'archived' } });
    await flush();

    expect(element.shadowRoot.querySelector('lightning-tabset').activeTabValue).toBe('archived');
    expect(element.shadowRoot.querySelector('c-archived-records')).not.toBeNull();
  });

  it('opens the area by a namespaced key, and ignores an area it does not know', async () => {
    const element = await render();
    CurrentPageReference.emit({ state: { ns__panel: 'nothing' } });
    await flush();
    expect(element.shadowRoot.querySelector('lightning-tabset').activeTabValue).toBe('backup');

    CurrentPageReference.emit({ state: { ns__panel: 'archive' } });
    await flush();
    expect(element.shadowRoot.querySelector('lightning-tabset').activeTabValue).toBe('archive');
    expect(element.shadowRoot.querySelector('c-archive-rules')).not.toBeNull();
  });

  it('creates an area when it is first opened, and keeps the ones already open', async () => {
    const element = await render();
    element.shadowRoot
      .querySelector('lightning-tab[data-id="tab-archive"]')
      .dispatchEvent(new CustomEvent('active'));
    await flush();

    expect(element.shadowRoot.querySelector('c-archive-rules')).not.toBeNull();
    expect(element.shadowRoot.querySelector('c-backup-sets')).not.toBeNull();
  });
});

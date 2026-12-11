// Test wire adapters are emitted to on purpose, which is how a wired component is driven from a test.
/* eslint-disable @lwc/lwc/no-unexpected-wire-adapter-usages */
import { createElement } from 'lwc';
import ArchiveAndBackup from 'c/archiveAndBackup';
import { expectAccessible } from 'barn/a11y';
import canViewArchive from '@salesforce/apex/ArchiveController.canViewArchive';

// Someone who reached the tab with none of the tools' permissions.
jest.mock('@salesforce/customPermission/Manage_BarnCRM_Settings', () => ({ default: false }), {
  virtual: true
});
jest.mock('@salesforce/customPermission/Record_Finder_And_Export', () => ({ default: true }), {
  virtual: true
});
jest.mock('@salesforce/customPermission/Bulk_Delete_Records', () => ({ default: false }), {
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

describe('c-archive-and-backup without access', () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
  });

  it('says why nothing is shown once the archive grant is checked, and loads no area', async () => {
    const element = createElement('c-archive-and-backup', { is: ArchiveAndBackup });
    document.body.appendChild(element);
    await flush();
    expect(element.shadowRoot.querySelector('[data-id="no-access"]')).toBeNull();

    canViewArchive.emit(false);
    await flush();
    expect(element.shadowRoot.querySelector('[data-id="no-access"]').textContent).toBe(
      'c.Core_ArchiveAndBackup_NoAccess'
    );
    expect(element.shadowRoot.querySelector('lightning-tabset')).toBeNull();
    await expectAccessible(element);
  });

  it('shows Archived Records alone to a holder of the big object grant', async () => {
    const element = createElement('c-archive-and-backup', { is: ArchiveAndBackup });
    document.body.appendChild(element);
    canViewArchive.emit(true);
    await flush();

    const tabs = Array.from(element.shadowRoot.querySelectorAll('lightning-tab')).map(
      (tab) => tab.value
    );
    expect(tabs).toEqual(['archived']);
    expect(element.shadowRoot.querySelector('c-archived-records')).not.toBeNull();
  });
});

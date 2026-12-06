import { createElement } from 'lwc';
import JobHistory from 'c/jobHistory';
import getRecentBatches from '@salesforce/apex/ImportController.getRecentBatches';
import getUpdatePage from '@salesforce/apex/BulkUpdateController.getPage';
import getDeletePage from '@salesforce/apex/BulkDeleteController.getPage';
import getJobRuns from '@salesforce/apex/DataManagerController.getJobRuns';

jest.mock('@salesforce/apex/DataManagerController.getJobRuns', () => ({ default: jest.fn() }), {
  virtual: true
});

jest.mock('@salesforce/customPermission/Manage_BarnCRM_Settings', () => ({ default: false }), {
  virtual: true
});
jest.mock('@salesforce/customPermission/Bulk_Update_Records', () => ({ default: true }), {
  virtual: true
});
jest.mock('@salesforce/customPermission/Bulk_Delete_Records', () => ({ default: false }), {
  virtual: true
});
jest.mock('@salesforce/apex/ImportController.getRecentBatches', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/BulkUpdateController.getPage', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/BulkDeleteController.getPage', () => ({ default: jest.fn() }), {
  virtual: true
});

// eslint-disable-next-line @lwc/lwc/no-async-operation
const flush = () => new Promise((resolve) => setTimeout(resolve, 0));

async function render() {
  const element = createElement('c-job-history', { is: JobHistory });
  document.body.appendChild(element);
  await flush();
  await flush();
  return element;
}

describe('c-job-history with only the bulk update permission', () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it('reads only the bulk updates, never the controllers the person was not granted', async () => {
    getUpdatePage.mockResolvedValue({ allowed: true, jobs: [] });
    getJobRuns.mockResolvedValue(null);
    const element = await render();

    expect(getRecentBatches).not.toHaveBeenCalled();
    expect(getDeletePage).not.toHaveBeenCalled();
    expect(getUpdatePage).toHaveBeenCalled();
    expect(element.shadowRoot.querySelector('lightning-card')).not.toBeNull();
    expect(element.shadowRoot.querySelector('[data-id="filter"]')).toBeNull();
  });

  it('lists the job runs someone may read, filterable by their kinds', async () => {
    getUpdatePage.mockResolvedValue({ allowed: false, jobs: [] });
    getJobRuns.mockResolvedValue([
      { id: 'a0C000000000001', name: 'JR-000001', kind: 'Receipt Run', kindLabel: 'Receipt Run' },
      {
        id: 'a0C000000000002',
        name: 'JR-000002',
        kind: 'Acknowledgment Run',
        kindLabel: 'Thank-You Run'
      }
    ]);
    const element = await render();

    expect(element.shadowRoot.querySelectorAll('[data-id="job-row"]')).toHaveLength(2);
    const filter = element.shadowRoot.querySelector('[data-id="filter"]');
    expect(filter.options.map((option) => option.value)).toEqual([
      'all',
      'Run:Acknowledgment Run',
      'Run:Receipt Run'
    ]);
    expect(filter.options[1].label).toBe('Thank-You Run');
  });
});

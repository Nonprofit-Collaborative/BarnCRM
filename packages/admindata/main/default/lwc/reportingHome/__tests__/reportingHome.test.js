import { createElement } from 'lwc';
import ReportingHome from 'c/reportingHome';
import getContext from '@salesforce/apex/ReportingQueryService.getContext';
import listObjects from '@salesforce/apex/ReportingQueryService.listObjects';
import { expectAccessible } from 'barn/a11y';

jest.mock('@salesforce/apex/ReportingQueryService.getContext', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/ReportingQueryService.listObjects', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock(
  '@salesforce/apex/ReportingQueryService.run',
  () => ({ default: jest.fn(() => Promise.resolve({ rows: [] })) }),
  {
    virtual: true
  }
);
jest.mock('@salesforce/apex/ReportingQueryService.page', () => ({ default: jest.fn() }), {
  virtual: true
});

const TEMPLATES = {
  templates: [
    {
      key: 'giving',
      requires: ['Gift__c'],
      title: 'Giving Overview',
      description: 'Giving by month',
      widgets: [{ report: { object: 'Gift__c', columns: [{ path: 'Name' }] } }]
    },
    {
      key: 'board',
      requires: ['Board_Member__c'],
      title: 'Board',
      widgets: [{ report: { object: 'Board_Member__c' } }]
    }
  ]
};

function flush() {
  // eslint-disable-next-line @lwc/lwc/no-async-operation
  return new Promise((resolve) => setTimeout(resolve, 0));
}

async function mount() {
  const element = createElement('c-reporting-home', { is: ReportingHome });
  document.body.appendChild(element);
  for (let i = 0; i < 4; i++) {
    // eslint-disable-next-line no-await-in-loop
    await flush();
  }
  return element;
}

const find = (element, id) => element.shadowRoot.querySelector(`[data-id="${id}"]`);
const findAll = (element, id) => [...element.shadowRoot.querySelectorAll(`[data-id="${id}"]`)];

describe('c-reporting-home', () => {
  beforeEach(() => {
    getContext.mockResolvedValue({ canExport: false });
    listObjects.mockResolvedValue([
      { value: 'Contact', label: 'Contact' },
      // A namespaced org's name for Gift__c, built so no prefixed name is written out.
      { value: ['ns', 'Gift__c'].join('__'), label: 'Gift' }
    ]);
    global.fetch = jest.fn(() =>
      Promise.resolve({ ok: true, json: () => Promise.resolve(TEMPLATES) })
    );
  });

  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
    delete global.fetch;
  });

  it('lists the dashboards of the installed modules', async () => {
    const element = await mount();
    const templates = findAll(element, 'template');
    expect(templates).toHaveLength(1);
    expect(templates[0].textContent).toContain('Giving Overview');
    expect(find(element, 'no-dashboards')).toBeNull();
    await expectAccessible(element);
  });

  it('opens a dashboard and comes back', async () => {
    const element = await mount();
    find(element, 'template').click();
    await flush();
    const dashboard = find(element, 'dashboard');
    expect(dashboard.definition.title).toBe('Giving Overview');
    expect(dashboard.context).toEqual({ canExport: false });
    expect(find(element, 'templates')).toBeNull();
    dashboard.dispatchEvent(new CustomEvent('close'));
    await flush();
    expect(find(element, 'dashboard')).toBeNull();
    expect(findAll(element, 'template')).toHaveLength(1);
  });

  it('says when no dashboard applies, and shows a load error', async () => {
    listObjects.mockResolvedValue([]);
    const element = await mount();
    expect(find(element, 'no-dashboards')).not.toBeNull();

    getContext.mockRejectedValue({ body: { message: 'Not allowed' } });
    global.fetch = jest.fn(() => Promise.reject(new Error('offline')));
    const failed = await mount();
    expect(find(failed, 'error').message).toBe('Not allowed');
    expect(find(failed, 'no-dashboards')).toBeNull();
  });

  it('shows no dashboards when the template file cannot be read', async () => {
    global.fetch = jest.fn(() => Promise.reject(new Error('offline')));
    const element = await mount();
    expect(findAll(element, 'template')).toHaveLength(0);
    expect(find(element, 'no-dashboards')).not.toBeNull();
  });
});

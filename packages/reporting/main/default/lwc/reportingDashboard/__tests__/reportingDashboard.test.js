import { createElement } from 'lwc';
import ReportingDashboard from 'c/reportingDashboard';
import runReport from '@salesforce/apex/ReportingQueryService.run';
import { expectAccessible } from 'barn/a11y';

jest.mock('@salesforce/apex/ReportingQueryService.run', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/ReportingQueryService.page', () => ({ default: jest.fn() }), {
  virtual: true
});

const GIVING = {
  title: 'Giving',
  description: 'Giving at a glance',
  filters: [
    { key: 'dates', kind: 'date', label: 'Gift Date' },
    { key: 'fund', kind: 'record', label: 'Fund', object: 'Fund__c' }
  ],
  widgets: [
    {
      key: 'total',
      title: 'Total',
      size: 'small',
      bindings: {
        dates: { field: 'Gift_Date__c', type: 'date' },
        fund: { field: 'Fund__c', related: { object: 'Gift_Allocation__c', field: 'Gift__c' } }
      },
      report: {
        object: 'Gift__c',
        measures: [{ fn: 'sum', path: 'Amount__c', label: 'Total', type: 'currency' }],
        view: { type: 'metric' }
      }
    },
    {
      key: 'people',
      title: 'Donors',
      size: 'large',
      report: { object: 'Contact', columns: [{ path: 'Name', label: 'Name' }] }
    }
  ]
};

function flush() {
  // eslint-disable-next-line @lwc/lwc/no-async-operation
  return new Promise((resolve) => setTimeout(resolve, 0));
}

async function mount(props) {
  const element = createElement('c-reporting-dashboard', { is: ReportingDashboard });
  Object.assign(element, { context: { canExport: true } }, props);
  document.body.appendChild(element);
  await flush();
  await flush();
  return element;
}

const find = (element, id) => element.shadowRoot.querySelector(`[data-id="${id}"]`);
const findAll = (element, id) => [...element.shadowRoot.querySelectorAll(`[data-id="${id}"]`)];

describe('c-reporting-dashboard', () => {
  beforeEach(() => {
    runReport.mockImplementation(({ requestJson }) => {
      const request = JSON.parse(requestJson);
      if (request.query.object === 'Fund__c') {
        return Promise.resolve({ rows: [{ Id: 'a01000000000001AAA', Name: 'General' }] });
      }
      return Promise.resolve(
        request.measures.length
          ? { groups: [{ keys: [], labels: [], values: [10] }] }
          : { rows: [] }
      );
    });
  });

  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it('shows a dashboard with its filters and narrows bound widgets when a filter changes', async () => {
    const element = await mount({ definition: GIVING });
    expect(find(element, 'heading').textContent).toBe('Giving');
    expect(find(element, 'description').textContent).toBe('Giving at a glance');
    const views = findAll(element, 'widget-view');
    expect(views).toHaveLength(2);
    expect(views[0].heading).toBe('Total');
    expect(views[0].canExport).toBe(true);
    const fundRequest = runReport.mock.calls
      .map((call) => JSON.parse(call[0].requestJson))
      .find((request) => request.query.object === 'Fund__c');
    expect(fundRequest.query.fields).toEqual(['Name']);
    const pick = find(element, 'record-pick');
    expect(pick.options.map((option) => option.label)).toEqual(['c.Reporting_Dash_All', 'General']);
    await expectAccessible(element);

    const before = views[1].report;
    pick.dispatchEvent(new CustomEvent('change', { detail: { value: 'a01000000000001AAA' } }));
    await flush();
    const after = findAll(element, 'widget-view');
    expect(after[0].report.related[0].filter.conditions[0].value).toBe('a01000000000001AAA');
    expect(after[1].report).toBe(before);
    expect(after[1].unfiltered).toEqual(['Fund']);

    const range = find(element, 'filters').querySelector('c-reporting-range');
    range.dispatchEvent(new CustomEvent('change', { detail: { value: { range: 'LAST_YEAR' } } }));
    await flush();
    expect(findAll(element, 'widget-view')[0].report.dateRange).toEqual({
      range: 'LAST_YEAR',
      field: 'Gift_Date__c',
      type: 'date'
    });

    const refresh = jest.fn();
    findAll(element, 'widget-view').forEach((view) => {
      view.refresh = refresh;
    });
    find(element, 'refresh').click();
    expect(refresh).toHaveBeenCalledTimes(2);
  });

  it('searches a record filter by name and says when a dashboard has no widgets', async () => {
    const element = await mount({ definition: GIVING });
    const search = element.shadowRoot.querySelector('.record__search');
    search.dispatchEvent(new CustomEvent('change', { detail: { value: 'Gen' } }));
    // eslint-disable-next-line @lwc/lwc/no-async-operation
    await new Promise((resolve) => setTimeout(resolve, 350));
    await flush();
    const searched = runReport.mock.calls
      .map((call) => JSON.parse(call[0].requestJson))
      .filter((request) => request.query.object === 'Fund__c')
      .pop();
    expect(JSON.stringify(searched.query)).toContain('Gen');

    element.definition = { title: 'Empty', filters: [], widgets: [] };
    await flush();
    expect(find(element, 'empty')).not.toBeNull();
  });

  it('closes on Back', async () => {
    const element = await mount({ definition: GIVING });
    const close = jest.fn();
    element.addEventListener('close', close);
    find(element, 'back').click();
    expect(close).toHaveBeenCalled();
  });
});

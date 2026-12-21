import { createElement } from 'lwc';
import { graphql } from 'lightning/graphql';
import ProjectsTimesheet from 'c/projectsTimesheet';
import getWeek from '@salesforce/apex/ProjectTimesheetController.getWeek';
import saveWeek from '@salesforce/apex/ProjectTimesheetController.saveWeek';
import submitWeek from '@salesforce/apex/ProjectTimesheetController.submitWeek';
import recallWeek from '@salesforce/apex/ProjectTimesheetController.recallWeek';
import addExpense from '@salesforce/apex/ProjectTimesheetController.addExpense';
import { setHelpTextForTest } from 'c/barnHelpText';
import { jsonContaining } from 'barn/jsonText';
import { localIsoDate } from 'c/findCsv';
import { addDays, mondayOf } from 'c/projectsTimesheetModel';

// The page opens on the current week, so the fixture entries sit on this week's Monday and Tuesday.
const MONDAY = mondayOf(localIsoDate());
const TUESDAY = addDays(MONDAY, 1);

jest.mock('@salesforce/apex/ProjectTimesheetController.getWeek', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/ProjectTimesheetController.saveWeek', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock(
  '@salesforce/apex/ProjectTimesheetController.submitWeek',
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  '@salesforce/apex/ProjectTimesheetController.recallWeek',
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  '@salesforce/apex/ProjectTimesheetController.addExpense',
  () => ({ default: jest.fn() }),
  { virtual: true }
);

const flush = () =>
  // eslint-disable-next-line @lwc/lwc/no-async-operation
  new Promise((resolve) => setTimeout(resolve, 0));

const entry = (id, date, hours, status) => ({
  id,
  projectId: 'a01000000000001AAA',
  projectName: 'Rollout',
  taskId: 'a03000000000001AAA',
  taskName: 'Build',
  billable: true,
  entryDate: date,
  hours,
  status
});

const WEEK = (status = 'Open') => ({
  enabled: true,
  expensesEnabled: true,
  entries: [entry('e1', MONDAY, 4, status), entry('e2', TUESDAY, 3, status)],
  expenses: [],
  projects: [{ id: 'a01000000000001AAA', name: 'Rollout' }]
});

function mount() {
  const element = createElement('c-projects-timesheet', { is: ProjectsTimesheet });
  document.body.appendChild(element);
  return element;
}

const find = (element, id) => element.shadowRoot.querySelector(`[data-id="${id}"]`);
const all = (element, id) => element.shadowRoot.querySelectorAll(`[data-id="${id}"]`);

describe('c-projects-timesheet', () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it('says the page is off when approvals are off and draws no grid', async () => {
    getWeek.mockResolvedValue({ enabled: false, entries: [], expenses: [], projects: [] });
    const element = mount();
    await flush();
    expect(find(element, 'off')).not.toBeNull();
    expect(find(element, 'grid')).toBeNull();
  });

  it('draws the week with totals, saves an edited cell and submits', async () => {
    setHelpTextForTest({ Projects_Timesheet_HoursFor: 'Hours, {0}, {1}' });
    getWeek.mockResolvedValue(WEEK());
    saveWeek.mockResolvedValue(1);
    submitWeek.mockResolvedValue(2);
    const element = mount();
    await flush();
    expect(all(element, 'row')).toHaveLength(1);
    expect(find(element, 'week-total').textContent).toBe('7');
    expect(find(element, 'save').disabled).toBe(true);
    expect(find(element, 'submit').disabled).toBe(false);

    const cells = Array.from(all(element, 'cell'));
    const labels = cells.map((item) => item.label);
    expect(new Set(labels).size).toBe(labels.length);
    expect(labels[0]).toMatch(/^Hours, .+, Mon \d+$/);
    const cell = cells[0];
    cell.value = '5';
    cell.dispatchEvent(new CustomEvent('change'));
    await flush();
    expect(find(element, 'save').disabled).toBe(false);
    expect(find(element, 'submit').disabled).toBe(true);
    find(element, 'save').click();
    await flush();
    expect(saveWeek).toHaveBeenCalledWith({
      cellsJson: jsonContaining([{ id: 'e1', hours: 5, workDate: MONDAY }])
    });
    find(element, 'submit').click();
    await flush();
    expect(submitWeek).toHaveBeenCalledWith({
      weekStart: expect.stringMatching(/^\d{4}-\d{2}-\d{2}$/)
    });
  });

  it('locks submitted cells, recalls, and refuses to empty a cell', async () => {
    getWeek.mockResolvedValue(WEEK('Submitted'));
    recallWeek.mockResolvedValue(2);
    const element = mount();
    await flush();
    expect(all(element, 'cell')[0].disabled).toBe(true);
    expect(find(element, 'recall').disabled).toBe(false);
    find(element, 'recall').click();
    await flush();
    expect(recallWeek).toHaveBeenCalled();

    getWeek.mockResolvedValue(WEEK());
    find(element, 'this-week').click();
    await flush();
    const cell = all(element, 'cell')[0];
    cell.value = '';
    cell.dispatchEvent(new CustomEvent('change'));
    await flush();
    find(element, 'save').click();
    await flush();
    expect(saveWeek).not.toHaveBeenCalled();
    expect(find(element, 'error-message').message).toBe('c.Projects_Timesheet_Cleared');
  });

  it('adds a row for a project and task and adds an expense', async () => {
    getWeek.mockResolvedValue({ ...WEEK(), entries: [] });
    addExpense.mockResolvedValue('a09000000000001AAA');
    const element = mount();
    await flush();
    find(element, 'row-project').dispatchEvent(
      new CustomEvent('change', { detail: { value: 'a01000000000001AAA' } })
    );
    await flush();
    expect(graphql.getLastConfig().variables).toEqual({ projectId: 'a01000000000001AAA' });
    graphql.emit({
      uiapi: {
        query: {
          Project_Task__c: {
            edges: [{ node: { Id: 'a03000000000001AAA', Name: { value: 'Build' } } }]
          }
        }
      }
    });
    await flush();
    expect(find(element, 'row-task').options).toEqual([
      { label: 'Build', value: 'a03000000000001AAA' }
    ]);
    find(element, 'add-row-button').click();
    await flush();
    expect(all(element, 'row')).toHaveLength(1);

    const form = find(element, 'expense-form');
    const set = (field, value) => {
      const input = form.querySelector(`[data-field="${field}"]`);
      input.dispatchEvent(new CustomEvent('change', { detail: { value } }));
    };
    set('projectId', 'a01000000000001AAA');
    set('amount', '12.5');
    find(element, 'add-expense').click();
    await flush();
    expect(addExpense).toHaveBeenCalledWith(
      expect.objectContaining({
        projectId: 'a01000000000001AAA',
        amount: 12.5,
        category: 'Travel',
        billable: false
      })
    );
    expect(find(element, 'receipt')).not.toBeNull();
  });
});

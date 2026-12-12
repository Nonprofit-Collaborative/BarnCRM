import { createElement } from 'lwc';
import ProgramDashboard from 'c/programDashboard';
import getDashboard from '@salesforce/apex/ProgramDashboardController.getDashboard';
import { getObjectInfos } from 'lightning/uiObjectInfoApi';
import {
  attendanceRate,
  isoDate,
  periodRange,
  programRows,
  rateFraction,
  tiles,
  toolTiles
} from '../dashboardRows';

const OBJECT_INFOS = {
  results: [
    {
      statusCode: 200,
      result: { apiName: 'Program__c', label: 'Program', labelPlural: 'Programs' }
    },
    { statusCode: 403, result: [] },
    {
      statusCode: 200,
      result: { apiName: 'Session__c', label: 'Session', labelPlural: 'Sessions' }
    }
  ]
};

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

jest.mock(
  '@salesforce/apex/ProgramDashboardController.getDashboard',
  () => ({ default: jest.fn() }),
  { virtual: true }
);

const DASHBOARD = {
  canSee: true,
  activePrograms: 2,
  moreThanShown: false,
  totals: {
    openEnrollments: 12,
    newEnrollments: 3,
    completedEnrollments: 1,
    peopleServed: 9,
    peopleCounted: 25,
    delivered: 30,
    deliveries: 40
  },
  programs: [
    {
      programId: 'a08000000000001AAA',
      name: 'Pantry',
      status: 'Active',
      openEnrollments: 10,
      newEnrollments: 3,
      completedEnrollments: 1,
      peopleServed: 9,
      peopleCounted: 25,
      delivered: 30,
      deliveries: 40
    },
    { programId: 'a08000000000002AAA', name: 'Tutoring', status: 'Active' }
  ]
};

// eslint-disable-next-line @lwc/lwc/no-async-operation
const flush = () => new Promise((resolve) => setTimeout(resolve, 0));

function mount() {
  const element = createElement('c-program-dashboard', { is: ProgramDashboard });
  document.body.appendChild(element);
  return element;
}

const one = (element, id) => element.shadowRoot.querySelector(`[data-id="${id}"]`);
const all = (element, id) => element.shadowRoot.querySelectorAll(`[data-id="${id}"]`);

describe('dashboardRows (framework free)', () => {
  const today = new Date(2026, 9, 31);

  it('works out each period, both ends included', () => {
    expect(periodRange('thisMonth', today)).toEqual({
      fromDate: '2026-10-01',
      toDate: '2026-10-31'
    });
    expect(periodRange('lastMonth', today)).toEqual({
      fromDate: '2026-09-01',
      toDate: '2026-09-30'
    });
    expect(periodRange('thisYear', today)).toEqual({
      fromDate: '2026-01-01',
      toDate: '2026-12-31'
    });
    expect(periodRange('lastYear', today)).toEqual({
      fromDate: '2025-01-01',
      toDate: '2025-12-31'
    });
    expect(periodRange('last12Months', today)).toEqual({
      fromDate: '2025-11-01',
      toDate: '2026-10-31'
    });
    expect(periodRange('lastMonth', new Date(2026, 0, 15)).fromDate).toBe('2025-12-01');
    expect(periodRange('unknown', today)).toEqual(periodRange('thisMonth', today));
    expect(isoDate(new Date(2026, 1, 3))).toBe('2026-02-03');
  });

  it('turns the periods over between 31 December and 1 January', () => {
    const lastDay = new Date(2026, 11, 31);
    const firstDay = new Date(2027, 0, 1);
    expect(periodRange('thisYear', lastDay)).toEqual({
      fromDate: '2026-01-01',
      toDate: '2026-12-31'
    });
    expect(periodRange('last12Months', lastDay)).toEqual({
      fromDate: '2026-01-01',
      toDate: '2026-12-31'
    });
    expect(periodRange('thisYear', firstDay)).toEqual({
      fromDate: '2027-01-01',
      toDate: '2027-12-31'
    });
    expect(periodRange('lastYear', firstDay)).toEqual({
      fromDate: '2026-01-01',
      toDate: '2026-12-31'
    });
    expect(periodRange('lastMonth', firstDay)).toEqual({
      fromDate: '2026-12-01',
      toDate: '2026-12-31'
    });
    expect(periodRange('last12Months', firstDay)).toEqual({
      fromDate: '2026-02-01',
      toDate: '2027-01-31'
    });
  });

  it('ends February on the 29th in a leap year and the 28th otherwise', () => {
    expect(periodRange('thisMonth', new Date(2028, 1, 29))).toEqual({
      fromDate: '2028-02-01',
      toDate: '2028-02-29'
    });
    expect(periodRange('lastMonth', new Date(2028, 2, 15))).toEqual({
      fromDate: '2028-02-01',
      toDate: '2028-02-29'
    });
    expect(periodRange('lastMonth', new Date(2027, 2, 15))).toEqual({
      fromDate: '2027-02-01',
      toDate: '2027-02-28'
    });
  });

  it('gives the attendance rate, or the none label', () => {
    expect(attendanceRate({ delivered: 30, deliveries: 40 }, 'None')).toBe('75%');
    expect(attendanceRate({ delivered: 0, deliveries: 0 }, 'None')).toBe('None');
    expect(attendanceRate(undefined, 'None')).toBe('None');
  });

  it('builds the tiles and the program rows', () => {
    const labels = { noRate: 'None', activePrograms: 'Active' };
    const shown = tiles(DASHBOARD, labels);
    expect(shown.map((tile) => tile.key)).toEqual([
      'active',
      'open',
      'new',
      'people',
      'counted',
      'delivered',
      'rate'
    ]);
    expect(shown[0]).toMatchObject({ value: 2, formatStyle: 'decimal' });
    expect(shown[4].value).toBe(25);
    expect(shown[6]).toMatchObject({ value: 0.75, formatStyle: 'percent' });
    expect(
      tiles({ canSee: true, totals: {} }, { ...labels, attendanceRate: 'Rate' })[6]
    ).toMatchObject({ value: '-', label: 'Rate: None' });
    expect(tiles({ canSee: false }, labels)).toEqual([]);
    expect(rateFraction({ delivered: 1, deliveries: 4 })).toBe(0.25);
    expect(rateFraction({})).toBeNull();

    const rows = programRows(DASHBOARD, 'None');
    expect(rows[0].href).toBe('/lightning/r/Program__c/a08000000000001AAA/view');
    expect(rows[0]).toMatchObject({ rate: '75%', ratePercent: 75 });
    expect(rows[1]).toMatchObject({
      openEnrollments: 0,
      delivered: 0,
      rate: 'None',
      ratePercent: 0
    });
    expect(programRows(undefined, 'None')).toEqual([]);
  });

  it('builds a tool tile for each Programs tab the person can read, in tab order', () => {
    const shown = toolTiles(
      OBJECT_INFOS,
      ['Program__c', 'Cohort__c', 'Session__c'],
      (apiName) => `line ${apiName}`,
      () => 'custom:custom1'
    );
    expect(shown.map((tile) => tile.label)).toEqual(['Programs', 'Sessions']);
    expect(shown[1]).toMatchObject({
      name: 'Session__c',
      description: 'line Session__c',
      href: '/lightning/o/Session__c/home'
    });
    const none = () => '';
    expect(toolTiles(undefined, ['Program__c'], none, none)).toEqual([]);
  });
});

describe('c-program-dashboard', () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it('loads this month and shows the tiles and a row per program', async () => {
    getDashboard.mockResolvedValue(DASHBOARD);
    const element = mount();
    await flush();

    const args = getDashboard.mock.calls[0][0];
    expect(args.fromDate).toMatch(/^\d{4}-\d{2}-01$/);
    const tileOf = (key) => element.shadowRoot.querySelector(`[data-id="tile"][data-key="${key}"]`);
    expect(all(element, 'tile').length).toBe(7);
    expect(tileOf('rate').value).toBe(0.75);
    expect(tileOf('rate').formatStyle).toBe('percent');
    expect(tileOf('counted').value).toBe(25);
    expect(all(element, 'row-counted')[0].value).toBe(25);
    expect(all(element, 'rate')[0].valueText).toBe('75%');
    expect(all(element, 'program-row').length).toBe(2);
    expect(one(element, 'no-programs')).toBeNull();

    // eslint-disable-next-line @lwc/lwc/no-unexpected-wire-adapter-usages
    getObjectInfos.emit(OBJECT_INFOS);
    await flush();
    const groups = one(element, 'tools').groups;
    expect(groups[0].tiles.map((tile) => tile.name)).toEqual(['Program__c', 'Session__c']);
  });

  it('loads again for another period', async () => {
    getDashboard.mockResolvedValue(DASHBOARD);
    const element = mount();
    await flush();

    const picker = one(element, 'period');
    picker.dispatchEvent(new CustomEvent('change', { detail: { value: 'lastYear' } }));
    await flush();

    expect(getDashboard).toHaveBeenCalledTimes(2);
    const args = getDashboard.mock.calls[1][0];
    expect(args.fromDate.endsWith('-01-01')).toBe(true);
    expect(args.toDate.endsWith('-12-31')).toBe(true);
  });

  it('says so when the period holds too many deliveries to total', async () => {
    getDashboard.mockResolvedValue({ ...DASHBOARD, deliveriesTooLarge: true });
    const element = mount();
    await flush();
    expect(one(element, 'deliveries-too-large')).not.toBeNull();
  });

  it('says so with no programs, no access, or a failed load', async () => {
    getDashboard.mockResolvedValue({ ...DASHBOARD, programs: [], moreThanShown: true });
    const element = mount();
    await flush();
    const empty = one(element, 'no-programs');
    expect(empty.size).toBe('compact');
    expect(empty.heading).toBe('c.Programs_Dashboard_NoPrograms');
    expect(empty.message).toBe('c.Programs_Dashboard_NoProgramsNext');
    expect(one(element, 'more')).not.toBeNull();

    getDashboard.mockResolvedValue({ canSee: false });
    const second = mount();
    await flush();
    expect(one(second, 'no-access')).not.toBeNull();
    expect(all(second, 'tile').length).toBe(0);

    getDashboard.mockRejectedValue({});
    const third = mount();
    await flush();
    expect(one(third, 'error').message).toContain('Programs_Fail_Dashboard');
    expect(one(third, 'error').variant).toBe('error');
  });

  it('opens on the first-run panel before the first program, and New Program opens the form', async () => {
    getDashboard.mockResolvedValue({
      ...DASHBOARD,
      programs: [],
      activePrograms: 0,
      firstRun: true
    });
    const element = mount();
    await flush();

    const panel = one(element, 'first-run');
    expect(panel.illustration).toBe('setup');
    expect(panel.heading).toBe('c.Programs_Dashboard_FirstRunHeading');
    expect(all(element, 'tile').length).toBe(0);
    expect(one(element, 'no-programs')).toBeNull();
    expect(one(element, 'tools')).not.toBeNull();

    one(element, 'first-run-new').click();
    expect(mockNavigate).toHaveBeenCalledWith({
      type: 'standard__objectPage',
      attributes: { objectApiName: 'Program__c', actionName: 'new' }
    });
  });
});

import { LightningElement, api } from 'lwc';
import runReport from '@salesforce/apex/ReportingQueryService.run';
import { helpText } from 'c/barnHelpText';
import { format } from 'c/barnFormat';
import { messageFrom } from 'c/findCsv';
import {
  applyFilters,
  newDashboard,
  normalizeDashboard,
  normalizeReport,
  runRequest
} from 'c/reportingModel';

const RECORD_CHOICES = 50;
const SEARCH_DELAY = 300;

/** Grid widths per widget size: phone full width; small a third and medium a half on desktop. */
const SIZE_CLASSES = {
  small: 'slds-col slds-size_1-of-1 slds-medium-size_1-of-2 slds-large-size_1-of-3',
  medium: 'slds-col slds-size_1-of-1 slds-large-size_1-of-2',
  large: 'slds-col slds-size_1-of-1'
};

/**
 * One Advanced Reporting dashboard: report widgets in a grid under one filter bar. A date
 * filter replaces each bound widget's date range; a record filter (a fund, a board, a job)
 * narrows each bound widget, through related records where the binding says so. Each widget
 * runs as the person, so everyone sees only the records they may read.
 */
export default class ReportingDashboard extends LightningElement {
  /** What the person may do: `{ canExport }`. */
  @api context = {};

  dashboard = newDashboard();
  values = {};
  cards = [];
  error = '';
  choices = {};
  searches = {};
  timers = {};

  /** The shipped dashboard to show. */
  @api
  get definition() {
    return this.dashboard;
  }
  set definition(value) {
    if (value) {
      this.dashboard = normalizeDashboard(value);
      this.values = {};
      this.arrange();
      this.loadAllChoices();
    }
  }

  disconnectedCallback() {
    Object.values(this.timers).forEach((timer) => clearTimeout(timer));
  }

  /** Works out each widget's report with the filter values; widgets run when theirs changes. */
  arrange() {
    const previous = new Map(this.cards.map((card) => [card.key, card]));
    this.cards = this.dashboard.widgets.map((widget) => {
      const applied = applyFilters(widget, this.dashboard.filters, this.values);
      const before = previous.get(widget.key);
      const same = before && JSON.stringify(before.report) === JSON.stringify(applied.report);
      return {
        key: widget.key,
        title: widget.title,
        css: SIZE_CLASSES[widget.size],
        report: same ? before.report : applied.report,
        unfiltered: applied.unfiltered
      };
    });
  }

  // ------------------------------------------------------------------------------------------
  // Read-outs
  // ------------------------------------------------------------------------------------------

  get heading() {
    return this.dashboard.title;
  }

  get canExport() {
    return !!(this.context && this.context.canExport);
  }

  get hasWidgets() {
    return this.cards.length > 0;
  }

  get filterRows() {
    return this.dashboard.filters.map((filter) => {
      const value = this.values[filter.key];
      const search = this.searches[filter.key] || '';
      return {
        ...filter,
        isDate: filter.kind === 'date',
        dateValue: filter.kind === 'date' ? value || null : null,
        recordValue: filter.kind === 'record' ? value || '' : '',
        search,
        searchLabel: format(helpText('Reporting', 'Reporting_Dash_FindRecord'), filter.label),
        options: [
          { value: '', label: helpText('Reporting', 'Reporting_Dash_All') },
          ...(this.choices[filter.key] || [])
        ]
      };
    });
  }

  get hasFilters() {
    return this.dashboard.filters.length > 0;
  }

  get labels() {
    return {
      back: helpText('Reporting', 'Reporting_Back'),
      filters: helpText('Reporting', 'Reporting_Dash_Filters'),
      refresh: helpText('Reporting', 'Reporting_Dash_Refresh'),
      empty: helpText('Reporting', 'Reporting_Dash_Empty'),
      emptyHelp: helpText('Reporting', 'Reporting_Dash_EmptyHelp')
    };
  }

  // ------------------------------------------------------------------------------------------
  // Filter bar
  // ------------------------------------------------------------------------------------------

  handleDateValue(event) {
    const key = event.target.dataset.key;
    this.values = { ...this.values, [key]: event.detail.value };
    this.arrange();
  }

  handleRecordValue(event) {
    const key = event.target.dataset.key;
    this.values = { ...this.values, [key]: event.detail.value || null };
    this.arrange();
  }

  handleRecordSearch(event) {
    const key = event.target.dataset.key;
    const term = event.detail.value || '';
    this.searches = { ...this.searches, [key]: term };
    clearTimeout(this.timers[key]);
    // eslint-disable-next-line @lwc/lwc/no-async-operation
    this.timers[key] = setTimeout(() => this.loadChoices(key), SEARCH_DELAY);
  }

  loadAllChoices() {
    this.choices = {};
    this.searches = {};
    this.dashboard.filters
      .filter((filter) => filter.kind === 'record')
      .forEach((filter) => this.loadChoices(filter.key));
  }

  /** The records a record filter offers: by name, holding the search text, as the person sees them. */
  async loadChoices(key) {
    const filter = this.dashboard.filters.find((entry) => entry.key === key);
    if (!filter || filter.kind !== 'record') {
      return;
    }
    const term = (this.searches[key] || '').trim();
    const report = normalizeReport({
      object: filter.object,
      columns: [{ path: 'Name', label: 'Name' }],
      filter: term
        ? { version: 1, conditions: [{ id: 1, field: 'Name', operator: 'contains', value: term }] }
        : '',
      sort: { by: 'Name', direction: 'asc' },
      limit: RECORD_CHOICES
    });
    try {
      const result = await runReport({ requestJson: JSON.stringify(runRequest(report)) });
      const chosen = this.values[key];
      const options = (result.rows || []).map((row) => ({
        value: row.Id,
        label: row.Name || row.Id
      }));
      const current = (this.choices[key] || []).find((option) => option.value === chosen);
      if (current && !options.some((option) => option.value === chosen)) {
        options.unshift(current);
      }
      this.choices = { ...this.choices, [key]: options };
    } catch (error) {
      this.error = messageFrom(error, helpText('Reporting', 'Reporting_Error_Generic'));
    }
  }

  handleRefresh() {
    this.template.querySelectorAll('c-reporting-view').forEach((view) => view.refresh());
  }

  handleBack() {
    this.dispatchEvent(new CustomEvent('close'));
  }
}

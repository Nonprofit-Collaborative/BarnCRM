import { LightningElement } from 'lwc';
import TEMPLATES_URL from '@salesforce/resourceUrl/BarnReporting_Templates';
import getContext from '@salesforce/apex/ReportingQueryService.getContext';
import listObjects from '@salesforce/apex/ReportingQueryService.listObjects';
import { helpText, isHelpLoaded, loadHelp } from 'c/barnHelpText';
import { format } from 'c/barnFormat';
import { messageFrom } from 'c/findCsv';
import { availableTemplates } from 'c/reportingModel';

/**
 * The Advanced Reporting tab: the shipped dashboards whose modules are installed and whose
 * records the person can read. Opens one in place in c/reportingDashboard.
 */
export default class ReportingHome extends LightningElement {
  helpReady = isHelpLoaded(['Reporting', 'Core']);
  loading = true;
  error = '';
  context = {};
  objects = [];
  templates = [];
  openDefinition = null;

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp(['Reporting', 'Core']).then(() => {
        this.helpReady = true;
      });
    }
    this.load();
  }

  async load() {
    this.loading = true;
    this.error = '';
    try {
      const [context, objects] = await Promise.all([getContext(), listObjects()]);
      this.context = context || {};
      this.objects = objects || [];
      this.templates = await this.loadTemplates();
    } catch (error) {
      this.error = messageFrom(error, helpText('Reporting', 'Reporting_Error_Generic'));
    } finally {
      this.loading = false;
    }
  }

  /** The shipped dashboards whose objects the person can report on (their modules are in). */
  async loadTemplates() {
    try {
      const response = await fetch(TEMPLATES_URL, { credentials: 'same-origin' });
      const body = response.ok ? await response.json() : null;
      const offered = new Set();
      for (const option of this.objects) {
        offered.add(option.value);
        // A namespaced org names objects with a prefix; the templates name them without one.
        offered.add(option.value.replace(/^[A-Za-z0-9]+__(?=.+__c$)/, ''));
      }
      return availableTemplates(body && body.templates, offered);
    } catch {
      return [];
    }
  }

  // ------------------------------------------------------------------------------------------
  // Read-outs
  // ------------------------------------------------------------------------------------------

  get isHome() {
    return !this.openDefinition;
  }

  get templateCards() {
    return this.templates.map((template) => ({
      key: template.key,
      title: template.dashboard.title,
      description: template.dashboard.description,
      count: format(
        helpText('Reporting', 'Reporting_Home_WidgetCount'),
        template.dashboard.widgets.length
      ),
      openLabel: format(helpText('Reporting', 'Reporting_Home_OpenNamed'), template.dashboard.title)
    }));
  }

  get hasTemplates() {
    return this.templates.length > 0;
  }

  get showTemplates() {
    return !this.loading && this.hasTemplates;
  }

  get showNoDashboards() {
    return !this.loading && !this.error && !this.hasTemplates;
  }

  get labels() {
    return {
      title: helpText('Reporting', 'Reporting_Home_Title'),
      purpose: helpText('Reporting', 'Reporting_Home_Purpose'),
      help: helpText('Reporting', 'Reporting_Home_Help'),
      loading: helpText('Reporting', 'Reporting_Loading'),
      dashboards: helpText('Reporting', 'Reporting_Home_Dashboards'),
      noDashboards: helpText('Reporting', 'Reporting_Home_NoDashboards'),
      noDashboardsHelp: helpText('Reporting', 'Reporting_Home_NoDashboardsHelp')
    };
  }

  // ------------------------------------------------------------------------------------------
  // Navigation within the tab
  // ------------------------------------------------------------------------------------------

  handleTemplate(event) {
    const key = event.currentTarget.dataset.entry;
    const template = this.templates.find((entry) => entry.key === key);
    this.openDefinition = template.dashboard;
  }

  handleClose() {
    this.openDefinition = null;
  }
}

import { LightningElement, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import getHomeModel from '@salesforce/apex/HubController.getHomeModel';
import getErrorReportId from '@salesforce/apex/HubController.getErrorReportId';
import getSettingsLink from '@salesforce/apex/SettingsController.getSettingsLink';
import ERROR_LOG from '@salesforce/schema/Error_Log__c';
import HEADING from '@salesforce/label/c.Core_HubHome_NeedsAttentionTitle';
import OPEN_ERROR_LOG from '@salesforce/label/c.Core_ErrorLogTile_ViewAll';
import OPEN_ERROR_REPORT from '@salesforce/label/c.Core_HubHome_ErrorReportLink';
import OPEN_HEALTH_CHECK from '@salesforce/label/c.Core_HubHome_HealthCheckLink';
import OPEN_ROLLUPS from '@salesforce/label/c.Core_Rollups_FreshnessLink';
import OPEN_ADDRESSES from '@salesforce/label/c.Core_SeasonalAddress_HubLink';
import { helpText, isHelpLoaded, loadHelp } from 'c/barnHelpText';

const ROLLUPS_SECTION = 'Rollups';
const ADDRESSES_SECTION = 'Addresses';

/** The link kinds a row can carry; the click handler opens each its own way. */
const LINK_ERROR_LOG = 'errorLog';
const LINK_ERROR_REPORT = 'errorReport';
const LINK_HEALTH_CHECK = 'healthCheck';
const LINK_ROLLUPS = 'rollups';
const LINK_ADDRESSES = 'addresses';

const ICONS = { error: 'utility:error', warning: 'utility:warning' };

function link(kind, label) {
  return { kind, label, key: kind };
}

// The icon is decorative: each row's sentence says what is wrong.
function row(key, severity, text, links) {
  return {
    key,
    severity,
    text,
    links,
    iconName: ICONS[severity],
    iconVariant: severity
  };
}

function errorRow(model) {
  const count = model.newErrorCount || 0;
  if (count === 0) {
    return null;
  }
  const capped = Boolean(model.newErrorCountCapped);
  let text =
    count === 1 && !capped
      ? helpText('Core', 'Core_HubHome_AttentionErrorOne')
      : helpText('Core', 'Core_HubHome_AttentionErrors', capped ? `${count}+` : count);
  // Install problems are part of the count, not added to it, so they are a clause of this row.
  if (model.installProblemCount > 0) {
    text +=
      ' ' + helpText('Core', 'Core_HubHome_AttentionInstallProblems', model.installProblemCount);
  }
  return row('errors', 'error', text, [
    link(LINK_ERROR_LOG, OPEN_ERROR_LOG),
    link(LINK_ERROR_REPORT, OPEN_ERROR_REPORT)
  ]);
}

function healthCheckRow(model) {
  if (!model.healthCheckTab) {
    return null;
  }
  const links = [link(LINK_HEALTH_CHECK, OPEN_HEALTH_CHECK)];
  if (!model.healthCheckRanAt) {
    return row('healthCheck', 'warning', helpText('Core', 'Core_HubHome_HealthCheckNever'), links);
  }
  const errors = model.healthCheckErrors || 0;
  const warnings = model.healthCheckWarnings || 0;
  if (errors === 0 && warnings === 0) {
    return null;
  }
  return row(
    'healthCheck',
    errors > 0 ? 'error' : 'warning',
    helpText('Core', 'Core_HubHome_AttentionHealthCheck', errors, warnings),
    links
  );
}

// Overdue only once rollups have run at all: before the first run the nightly job has not
// had its turn, which is not a fault.
function rollupsRow(model) {
  if (!model.rollupsInstalled || !model.rollupsStale || !model.rollupsLastCalculated) {
    return null;
  }
  return row('rollups', 'warning', helpText('Core', 'Core_Rollups_FreshnessStale'), [
    link(LINK_ROLLUPS, OPEN_ROLLUPS)
  ]);
}

// Overdue once the swap has run at all, as for rollups; not scheduled only while seasonal
// addresses are turned on, since an org that has them off has missed nothing.
function seasonalRow(model) {
  const links = [link(LINK_ADDRESSES, OPEN_ADDRESSES)];
  if (model.seasonalAddressStale && model.seasonalAddressLastRun) {
    return row('seasonal', 'warning', helpText('Core', 'Core_SeasonalAddress_Stale'), links);
  }
  if (model.seasonalAddressEnabled && !model.seasonalAddressScheduled) {
    return row('seasonal', 'warning', helpText('Core', 'Core_SeasonalAddress_NotScheduled'), links);
  }
  return null;
}

/**
 * The rows the card shows for a home model: only what needs action, errors first. Empty when
 * all is clear, and the card then hides.
 */
export function needsAttentionRows(model) {
  if (!model) {
    return [];
  }
  return [errorRow(model), healthCheckRow(model), rollupsRow(model), seasonalRow(model)].filter(
    Boolean
  );
}

/**
 * One Needs Attention card on the BarnCRM home page for people with Manage BarnCRM Settings: new
 * errors, an Org Checkup that has not run or found something, overdue rollups and an overdue
 * or unscheduled seasonal address swap, each with its link. Hidden when there is nothing to do.
 * It reads the home model every home page card shares, so it adds no server call of its own.
 */
export default class HubNeedsAttention extends NavigationMixin(LightningElement) {
  helpReady = isHelpLoaded('Core');
  labels = { heading: HEADING };

  model;
  errorMessage;

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp('Core').then(() => {
        this.helpReady = true;
      });
    }
  }

  @wire(getHomeModel)
  wiredModel({ data, error }) {
    if (data) {
      this.model = data;
      this.errorMessage = undefined;
    } else if (error) {
      this.errorMessage = helpText('Core', 'Core_HubHome_LoadErrorMessage');
    }
  }

  get rows() {
    return needsAttentionRows(this.model);
  }

  get shown() {
    return Boolean(this.errorMessage) || this.rows.length > 0;
  }

  handleLink(event) {
    const kind = event.currentTarget.dataset.kind;
    if (kind === LINK_ERROR_LOG) {
      this[NavigationMixin.Navigate]({
        type: 'standard__objectPage',
        attributes: { objectApiName: ERROR_LOG.objectApiName, actionName: 'list' },
        state: { filterName: 'New_Errors' }
      });
    } else if (kind === LINK_ERROR_REPORT) {
      this.openErrorReport();
    } else if (kind === LINK_HEALTH_CHECK) {
      // The tab is qualified for the org's namespace in Apex.
      this[NavigationMixin.Navigate]({
        type: 'standard__navItemPage',
        attributes: { apiName: this.model.healthCheckTab }
      });
    } else if (kind === LINK_ROLLUPS) {
      this.openSettings(ROLLUPS_SECTION);
    } else if (kind === LINK_ADDRESSES) {
      this.openSettings(ADDRESSES_SECTION);
    }
  }

  // The report's Id is asked for on the click, so the page load spends no call on it. A person
  // who cannot see the report lands on the Reports tab.
  async openErrorReport() {
    try {
      const reportId = await getErrorReportId();
      this[NavigationMixin.Navigate](
        reportId
          ? {
              type: 'standard__recordPage',
              attributes: { recordId: reportId, objectApiName: 'Report', actionName: 'view' }
            }
          : {
              type: 'standard__objectPage',
              attributes: { objectApiName: 'Report', actionName: 'home' }
            }
      );
    } catch {
      this.errorMessage = helpText('Core', 'Core_HubHome_LoadErrorMessage');
    }
  }

  // The tab and the section key are qualified for the org's namespace in Apex.
  async openSettings(section) {
    try {
      const settingsLink = await getSettingsLink();
      this[NavigationMixin.Navigate]({
        type: 'standard__navItemPage',
        attributes: { apiName: settingsLink.tabApiName },
        state: { [settingsLink.sectionKey]: section }
      });
    } catch {
      this.errorMessage = helpText('Core', 'Core_HubHome_LoadErrorMessage');
    }
  }
}

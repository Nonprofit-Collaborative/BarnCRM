import { LightningElement, wire } from 'lwc';
import { CurrentPageReference } from 'lightning/navigation';
import getSections from '@salesforce/apex/FundraisingSettingsController.sections';
import { iconFor } from 'c/barnIcons';
import { helpText, isHelpLoaded, loadHelp } from 'c/barnHelpText';

const RECEIPTS = 'receipts';
const DONOR_LEVELS = 'donorLevels';
const STEWARDSHIP = 'stewardship';
const ACCOUNTING_PERIODS = 'accountingPeriods';
const CONNECTIONS = 'connections';
/** The tools the Connections section holds, each shown only where it applies. */
const CONNECTION_TOOLS = [
  'opportunitySync',
  'campaignSync',
  'giftTransactionSync',
  'accountingExport'
];
const SECTIONS = [RECEIPTS, DONOR_LEVELS, STEWARDSHIP, ACCOUNTING_PERIODS, CONNECTIONS];

/**
 * The Fundraising Settings page (admin guide fundraising-settings.md): Receipts and Letters,
 * Donor Levels and Scores, Stewardship Plans, Accounting Periods and Connections, one tab each,
 * each created only when first opened. Apex says which sections this person may open in this
 * org; Connections holds the three record syncs and Accounting Export, each only where it
 * applies. BarnCRM Settings and Fundraising Home open the page, the
 * home tiles with the section to show as the `panel` page state. Each embedded tool keeps its
 * own server check.
 */
export default class FundraisingSettings extends LightningElement {
  helpReady = isHelpLoaded('Giving');
  icon = iconFor('Fundraising_Settings');

  labels = {
    get title() {
      return helpText('Giving', 'Giving_FundraisingSettings_Title');
    },
    get intro() {
      return helpText('Giving', 'Giving_FundraisingSettings_Intro');
    },
    get receipts() {
      return helpText('Giving', 'Giving_FundraisingSettings_Receipts');
    },
    get donorLevels() {
      return helpText('Giving', 'Giving_FundraisingSettings_DonorLevels');
    },
    get stewardship() {
      return helpText('Giving', 'Giving_FundraisingSettings_Stewardship');
    },
    get accountingPeriods() {
      return helpText('Giving', 'Giving_FundraisingSettings_AccountingPeriods');
    },
    get connections() {
      return helpText('Giving', 'Giving_FundraisingSettings_Connections');
    },
    get noAccess() {
      return helpText('Giving', 'Giving_FundraisingSettings_NoAccess');
    }
  };

  activeSection;
  /** The sections opened so far; a section stays loaded once opened. */
  opened = {};
  /** The section the page state asks for, kept until the sections are known. */
  wanted;
  /** What Apex allows: section and connection tool names. */
  allowed = [];
  checked = false;

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp('Giving').then(() => {
        this.helpReady = true;
      });
    }
  }

  /** The section a link names in the page state (`c__panel`, or the namespace's own prefix). */
  @wire(CurrentPageReference)
  wiredPageReference(reference) {
    const state = (reference && reference.state) || {};
    const key = Object.keys(state).find((name) => name.endsWith('__panel'));
    this.wanted = key && SECTIONS.includes(state[key]) ? state[key] : undefined;
    this.openWanted();
  }

  @wire(getSections)
  wiredSections({ data, error }) {
    if (data !== undefined || error) {
      this.allowed = data || [];
      this.checked = true;
      this.openWanted();
    }
  }

  may(name) {
    return this.allowed.includes(name);
  }

  get canSeeReceipts() {
    return this.may(RECEIPTS);
  }

  get canSeeDonorLevels() {
    return this.may(DONOR_LEVELS);
  }

  get canSeeStewardship() {
    return this.may(STEWARDSHIP);
  }

  get canSeeAccountingPeriods() {
    return this.may(ACCOUNTING_PERIODS);
  }

  get canSeeOpportunitySync() {
    return this.may('opportunitySync');
  }

  get canSeeCampaignSync() {
    return this.may('campaignSync');
  }

  get canSeeGiftTransactionSync() {
    return this.may('giftTransactionSync');
  }

  get canSeeAccountingExport() {
    return this.may('accountingExport');
  }

  get canSeeConnections() {
    return CONNECTION_TOOLS.some((tool) => this.may(tool));
  }

  /** The sections this person may open, in the order the tabs show them. */
  get sections() {
    return SECTIONS.filter((name) => {
      return name === CONNECTIONS ? this.canSeeConnections : this.may(name);
    });
  }

  get hasAnySection() {
    return this.sections.length > 0;
  }

  /** Nothing to show, said only once Apex has answered. */
  get showNoAccess() {
    return this.checked && !this.hasAnySection;
  }

  get receiptsOpened() {
    return Boolean(this.opened[RECEIPTS]);
  }

  get donorLevelsOpened() {
    return Boolean(this.opened[DONOR_LEVELS]);
  }

  get stewardshipOpened() {
    return Boolean(this.opened[STEWARDSHIP]);
  }

  get accountingPeriodsOpened() {
    return Boolean(this.opened[ACCOUNTING_PERIODS]);
  }

  get connectionsOpened() {
    return Boolean(this.opened[CONNECTIONS]);
  }

  /** Opens the section the page state names when this person may, else the first they may. */
  openWanted() {
    const sections = this.sections;
    if (this.wanted && sections.includes(this.wanted)) {
      this.open(this.wanted);
    } else if (!this.activeSection && sections.length) {
      this.open(sections[0]);
    }
  }

  open(name) {
    this.activeSection = name;
    if (!this.opened[name]) {
      this.opened = { ...this.opened, [name]: true };
    }
  }

  handleActive(event) {
    this.open(event.target.value);
  }
}

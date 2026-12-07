import { LightningElement, wire } from 'lwc';
import { CurrentPageReference, NavigationMixin } from 'lightning/navigation';
import canManageSettings from '@salesforce/customPermission/Manage_BarnCRM_Settings';
import canFind from '@salesforce/customPermission/Record_Finder_And_Export';
import getErrorTile from '@salesforce/apex/OrgOptimizerPageController.getErrorLogTile';
import getLastRun from '@salesforce/apex/OrgOptimizerPageController.getLastRun';
import { healthCheckBadge } from 'c/healthCheckBadge';
import { tabPageReference } from 'c/barnTabs';

import TITLE from '@salesforce/label/c.Core_OrgOptimizer_Title';
import OVERVIEW from '@salesforce/label/c.Core_OrgOptimizer_Overview';
import GROUP_DATA from '@salesforce/label/c.Core_OrgOptimizer_GroupData';
import GROUP_SETUP from '@salesforce/label/c.Core_OrgOptimizer_GroupSetup';
import QUALITY from '@salesforce/label/c.Core_DataHygiene_PageTitle';
import FIELD_UTILIZATION from '@salesforce/label/c.Core_FieldUtilization_PageTitle';
import DATA_DICTIONARY from '@salesforce/label/c.Core_DataDictionary_PageTitle';
import ACCESS_EXPLORER from '@salesforce/label/c.Core_AccessExplorer_Title';
import HEALTH_CHECK from '@salesforce/label/c.Core_HealthCheck_Title';
import ERRORS from '@salesforce/label/c.Core_OrgOptimizer_Errors';
import BADGE_ALL_CLEAR from '@salesforce/label/c.Core_OrgOptimizer_BadgeAllClear';
import BADGE_NEW from '@salesforce/label/c.Core_OrgOptimizer_BadgeNew';
import BADGE_NEED_ATTENTION from '@salesforce/label/c.Core_OrgOptimizer_BadgeNeedAttention';
import SHOW from '@salesforce/label/c.Core_DataJobs_Show';
import SECTIONS from '@salesforce/label/c.Core_Settings_SectionsHeading';
import { helpText, isHelpLoaded, loadHelp } from 'c/barnHelpText';
import { iconFor } from 'c/barnIcons';

const OVERVIEW_TAB = 'overview';
/** The Org Checkup tile and list item, which open Core's Org Checkup tab. */
const HEALTH_CHECK_TILE = 'healthCheck';
const ORG_CHECKUP_TAB = 'Org_Checkup';
/**
 * The page state key that names a section to open: `c__section`, or `<namespace>__section` once
 * BarnCRM has a namespace (NamespaceUtil.stateKey('section') in Apex), so no prefix is written
 * here. Values are the section names, for example `errors`.
 */
const SECTION_STATE_KEY = /(^|__)section$/;
const LEARN_MORE_URL =
  'https://github.com/Nonprofit-Collaborative/BarnCRM/blob/main/docs/admin-guide/org-optimizer.md';

function badge(label, variant) {
  return { badgeLabel: label, badgeVariant: variant };
}

/**
 * The Org Optimizer page (admin guide
 * org-optimizer.md), on the UX kit: a page shell, an Overview of tool tiles, and one
 * section per tool, chosen from the same vertical navigation with icons as BarnCRM Settings, or from a Show box under medium width; after a choice the focus
 * moves to the section. A link opens a section by page state (`c__section=errors`). A section's
 * component is created only when it is first opened, and stays, so opening the page runs no check.
 * The Org Checkup tile and list item open Core's Org Checkup tab, where Org Checkup runs, with
 * the storage and unused setup findings; the tile badges the stored last run. Tile badges show
 * only what is already known: the unread error count and the last Org Checkup run (two small
 * reads; the error count for administrators only), and the Data Quality result once that
 * section has reported it. The AI-Readiness Export opens from Data Dictionary. Data
 * Quality needs Find and Export Records; the other sections need Manage BarnCRM Settings. Each
 * embedded component keeps its own server check. Duplicates are on the Duplicate Manager tab.
 */
export default class OrgOptimizer extends NavigationMixin(LightningElement) {
  helpReady = isHelpLoaded('AdminData');

  labels = {
    title: TITLE,
    get intro() {
      return helpText('AdminData', 'Core_OrgOptimizer_Intro');
    },
    get helpText() {
      return helpText('AdminData', 'Core_OrgOptimizer_HelpText');
    },
    overview: OVERVIEW,
    quality: QUALITY,
    fieldUtilization: FIELD_UTILIZATION,
    dataDictionary: DATA_DICTIONARY,
    accessExplorer: ACCESS_EXPLORER,
    healthCheck: HEALTH_CHECK,
    errors: ERRORS,
    show: SHOW,
    sections: SECTIONS
  };

  learnMoreUrl = LEARN_MORE_URL;
  activeSection = OVERVIEW_TAB;
  /** The sections opened so far; a section stays loaded once opened. */
  opened = {};
  /** Set when the person chose a section, so the next render moves the focus to it. */
  focusPending = false;
  /** The stored last Org Checkup run (getLastRun), once read. */
  lastRun;
  /** Tile badges by section name, each { badgeLabel, badgeVariant }. */
  badges = {};

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp('AdminData').then(() => {
        this.helpReady = true;
      });
    }
    this.readHealthCheckBadge();
    if (canManageSettings) {
      this.readErrorBadge();
    }
  }

  get canSeeQuality() {
    return Boolean(canFind);
  }

  get isAdmin() {
    return Boolean(canManageSettings);
  }

  /** The Overview's tiles, grouped, for the sections the person may open. */
  get overviewGroups() {
    const dataTiles = [];
    if (canFind) {
      dataTiles.push(
        this.tile(
          'quality',
          QUALITY,
          helpText('AdminData', 'Core_OrgOptimizer_QualityText'),
          'standard:data_integration_hub'
        )
      );
    }
    // Org Checkup opens the Org Checkup tab, for everyone who opens the page.
    const setupTiles = [
      this.tile(
        'healthCheck',
        HEALTH_CHECK,
        helpText('AdminData', 'Core_OrgOptimizer_HealthCheckText'),
        'standard:approval'
      )
    ];
    if (canManageSettings) {
      dataTiles.push(
        this.tile(
          'fieldUtilization',
          FIELD_UTILIZATION,
          helpText('AdminData', 'Core_OrgOptimizer_FieldUtilizationText'),
          'standard:metrics'
        )
      );
      dataTiles.push(
        this.tile(
          'dataDictionary',
          DATA_DICTIONARY,
          helpText('AdminData', 'Core_OrgOptimizer_DataDictionaryText'),
          'standard:article'
        )
      );
      setupTiles.push(
        this.tile(
          'errors',
          ERRORS,
          helpText('AdminData', 'Core_OrgOptimizer_ErrorsText'),
          'standard:incident'
        ),
        this.tile(
          'accessExplorer',
          ACCESS_EXPLORER,
          helpText('AdminData', 'Core_OrgOptimizer_AccessExplorerText'),
          'standard:user_role'
        )
      );
    }
    return [
      { name: 'data', label: GROUP_DATA, tiles: dataTiles },
      { name: 'setup', label: GROUP_SETUP, tiles: setupTiles }
    ];
  }

  tile(name, label, description, iconName) {
    return { name, label, description, iconName, ...(this.badges[name] || {}) };
  }

  setBadge(name, value) {
    this.badges = { ...this.badges, [name]: value };
  }

  /**
   * The section list, grouped like the Overview and with the Overview tiles' icons, for the
   * vertical navigation: Overview first (the page's own tab icon), then each non-empty group.
   */
  get navigationGroups() {
    const groups = this.overviewGroups
      .filter((group) => group.tiles.length > 0)
      .map((group) => ({
        name: group.name,
        label: group.label,
        items: group.tiles.map((tile) => ({
          name: tile.name,
          label: tile.label,
          iconName: tile.iconName
        }))
      }));
    return [
      {
        name: 'start',
        label: TITLE,
        items: [{ name: OVERVIEW_TAB, label: OVERVIEW, iconName: iconFor('Org_Optimizer') }]
      },
      ...groups
    ];
  }

  /** Every section the person may open, in list order. */
  get sectionItems() {
    return this.navigationGroups.flatMap((group) => group.items);
  }

  /** The Show box's choices under medium width: the same sections, in the same order. */
  get sectionOptions() {
    return this.sectionItems.map((item) => ({ label: item.label, value: item.name }));
  }

  get activeSectionLabel() {
    const active = this.sectionItems.find((item) => item.name === this.activeSection);
    return active ? active.label : TITLE;
  }

  /** Only the active section shows; an opened section stays loaded, hidden, so it keeps its state. */
  get sectionClass() {
    const classes = {};
    this.sectionItems.forEach((item) => {
      classes[item.name] = item.name === this.activeSection ? '' : 'slds-hide';
    });
    return classes;
  }

  async readErrorBadge() {
    try {
      const tile = await getErrorTile({ rowCount: 1 });
      const count = (tile && tile.newCount) || 0;
      const shown = tile && tile.newCountCapped ? `${count}+` : String(count);
      this.setBadge(
        'errors',
        count > 0
          ? badge(BADGE_NEW.replace('{0}', shown), 'warning')
          : badge(BADGE_ALL_CLEAR, 'success')
      );
    } catch {
      // A badge is a hint: without it the tile still opens the section, which says what failed.
    }
  }

  async readHealthCheckBadge() {
    try {
      // One badge rule, shared with the Org Checkup summary on BarnCRM Home.
      this.lastRun = await getLastRun();
      this.setBadge('healthCheck', healthCheckBadge(this.lastRun));
    } catch {
      // As above: the Org Checkup tab itself reports a failure to read.
    }
  }

  handleQualitySummary(event) {
    const needsAttention = (event.detail && event.detail.needsAttention) || 0;
    this.setBadge(
      'quality',
      needsAttention > 0
        ? badge(BADGE_NEED_ATTENTION.replace('{0}', needsAttention), 'warning')
        : badge(BADGE_ALL_CLEAR, 'success')
    );
  }

  get qualityOpened() {
    return Boolean(this.opened.quality);
  }

  get fieldUtilizationOpened() {
    return Boolean(this.opened.fieldUtilization);
  }

  get dataDictionaryOpened() {
    return Boolean(this.opened.dataDictionary);
  }

  get errorsOpened() {
    return Boolean(this.opened.errors);
  }

  get accessExplorerOpened() {
    return Boolean(this.opened.accessExplorer);
  }

  /**
   * A link names a section to open by page state (the Access page's button, Settings' Open
   * the Error Log). Only a section the person may open is opened; any other value, Org Checkup
   * among them, leaves the page where it is.
   */
  @wire(CurrentPageReference)
  wiredPage(pageReference) {
    const state = (pageReference && pageReference.state) || {};
    const key = Object.keys(state).find((name) => SECTION_STATE_KEY.test(name));
    const requested = key ? state[key] : undefined;
    if (
      requested &&
      requested !== HEALTH_CHECK_TILE &&
      requested !== this.activeSection &&
      this.sectionItems.some((item) => item.name === requested)
    ) {
      this.openSection(requested);
    }
  }

  handleNavSelect(event) {
    this.chooseSection(event.detail.name);
  }

  handleShowChange(event) {
    this.chooseSection(event.detail.value);
  }

  handleSelectTool(event) {
    this.chooseSection(event.detail.name);
  }

  /**
   * A section the person chose: open it, then move the focus to it once it has rendered. Health
   * Check is Core's Org Checkup tab, so choosing it opens that tab instead.
   */
  async chooseSection(name) {
    if (!name) {
      return;
    }
    if (name === HEALTH_CHECK_TILE) {
      this[NavigationMixin.Navigate](await tabPageReference(ORG_CHECKUP_TAB));
      return;
    }
    this.openSection(name);
    this.focusPending = true;
  }

  renderedCallback() {
    if (!this.focusPending) {
      return;
    }
    const section = this.template.querySelector('[data-id="section-content"]');
    if (section) {
      this.focusPending = false;
      section.focus();
    }
  }

  openSection(name) {
    this.activeSection = name;
    if (!this.opened[name]) {
      this.opened = { ...this.opened, [name]: true };
    }
  }
}

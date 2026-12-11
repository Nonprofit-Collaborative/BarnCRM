import { LightningElement, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import canManageSettings from '@salesforce/customPermission/Manage_BarnCRM_Settings';
import canReviewDuplicates from '@salesforce/customPermission/Review_Duplicate_Suggestions';
import canManageMetadata from '@salesforce/customPermission/Manage_BarnCRM_Metadata';
import getToolLinks from '@salesforce/apex/DuplicateController.getToolLinks';
import panelStateKey from '@salesforce/apex/DuplicateController.panelStateKey';

import TITLE from '@salesforce/label/c.Core_DuplicateMatching_Title';
import REVIEW from '@salesforce/label/c.Core_DuplicateMatching_Review';
import REVIEW_COUNT from '@salesforce/label/c.Core_DuplicateMatching_ReviewCount';
import MATCHING_LOGIC from '@salesforce/label/c.Core_DuplicateMatching_MatchingLogic';
import { helpText, isHelpLoaded, loadHelp } from 'c/barnHelpText';
import { tabPageReference } from 'c/barnTabs';
import { toolIsOn } from 'c/toolOffPanel';

const REVIEW_AREA = 'review';
const MATCHING_LOGIC_AREA = 'matchingLogic';

/**
 * The Duplicate Manager tab (admin guide duplicates.md): one tab per area, each
 * created only when first opened. Review needs Manage BarnCRM Settings or Review Duplicate
 * Suggestions (BarnCRM Duplicate Manager, which reads the list but cannot scan, dismiss or
 * merge). Matching Logic needs Manage BarnCRM Settings or Manage BarnCRM Metadata; only the
 * latter may change a source. Each embedded component keeps its own server check.
 *
 * More Duplicate Tools lists the duplicate tools that live on their own tab
 * (`ToolLinkProvider`); the server returns only the ones this person may use, and a tile
 * opens that tab.
 */
export default class DuplicateMatching extends NavigationMixin(LightningElement) {
  helpReady = isHelpLoaded('Core');
  /** True while Duplicate Manager is turned off in BarnCRM Settings: the page shows the off panel. */
  toolOff = false;

  labels = {
    title: TITLE,
    get intro() {
      return helpText('Core', 'Core_DuplicateMatching_Intro');
    },
    review: REVIEW,
    matchingLogic: MATCHING_LOGIC,
    get moreTools() {
      return helpText('Core', 'Core_DuplicateMatching_MoreTools');
    },
    get noAccess() {
      return helpText('Core', 'Core_DuplicateMatching_NoAccess');
    }
  };

  activeArea;
  /** The areas opened so far; an area stays loaded once opened. */
  opened = {};
  /** The pairs waiting, as the review list counted them ("40", "50+"); empty for none. */
  reviewCount = '';
  /** The duplicate tools on other tabs this person may open. */
  toolLinks = [];
  /** The page state key that opens a tool's panel. */
  panelKey;

  @wire(panelStateKey)
  wiredPanelKey({ data }) {
    if (data) {
      this.panelKey = data;
    }
  }

  /** "Review (40)" once the list has loaded with pairs waiting, else "Review". */
  get reviewLabel() {
    return this.reviewCount ? REVIEW_COUNT.replace('{0}', this.reviewCount) : REVIEW;
  }

  handleCountChange(event) {
    this.reviewCount = (event.detail && event.detail.count) || '';
  }

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp('Core').then(() => {
        this.helpReady = true;
      });
    }
    toolIsOn('DuplicateReview').then((on) => {
      this.toolOff = !on;
    });
    const first = this.areas[0];
    if (first) {
      this.activeArea = first;
      this.opened = { [first]: true };
    }
    getToolLinks()
      .then((links) => {
        this.toolLinks = Array.isArray(links) ? links : [];
      })
      .catch(() => {
        // The tools on other tabs are an extra; the page works without them.
        this.toolLinks = [];
      });
  }

  get canSeeReview() {
    return Boolean(canManageSettings || canReviewDuplicates);
  }

  get canSeeMatchingLogic() {
    return Boolean(canManageSettings || canManageMetadata);
  }

  /** The areas this person may open, in the order the tabs show them. */
  get areas() {
    const areas = [];
    if (this.canSeeReview) {
      areas.push(REVIEW_AREA);
    }
    if (this.canSeeMatchingLogic) {
      areas.push(MATCHING_LOGIC_AREA);
    }
    return areas;
  }

  get hasAnyArea() {
    return this.areas.length > 0;
  }

  get hasToolLinks() {
    return this.toolLinks.length > 0;
  }

  /** Nothing to show at all: no area and no tool. */
  get showNoAccess() {
    return !this.hasAnyArea && !this.hasToolLinks;
  }

  get toolGroups() {
    return [
      {
        name: 'moreTools',
        label: this.labels.moreTools,
        tiles: this.toolLinks.map((link) => ({
          name: link.name,
          label: link.label,
          description: link.description,
          iconName: link.iconName
        }))
      }
    ];
  }

  get reviewOpened() {
    return Boolean(this.opened[REVIEW_AREA]);
  }

  get matchingLogicOpened() {
    return Boolean(this.opened[MATCHING_LOGIC_AREA]);
  }

  handleActive(event) {
    const name = event.target.value;
    this.activeArea = name;
    if (!this.opened[name]) {
      this.opened = { ...this.opened, [name]: true };
    }
  }

  async handleToolSelect(event) {
    const name = event.detail && event.detail.name;
    const link = this.toolLinks.find((candidate) => candidate.name === name);
    if (!link) {
      return;
    }
    const state = link.panel && this.panelKey ? { [this.panelKey]: link.panel } : undefined;
    this[NavigationMixin.Navigate](await tabPageReference(link.tabName, state));
  }
}

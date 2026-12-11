import { LightningElement, wire } from 'lwc';
import { CurrentPageReference } from 'lightning/navigation';
import canManageSettings from '@salesforce/customPermission/Manage_BarnCRM_Settings';

import AUTO_MERGE from '@salesforce/label/c.Core_AutoMerge_Tab';
import MERGE_RECORDS from '@salesforce/label/c.Core_GenericMerge_Tab';
import { helpText, isHelpLoaded, loadHelp } from 'c/barnHelpText';

const AUTO_MERGE_AREA = 'autoMerge';
const MERGE_RECORDS_AREA = 'mergeRecords';
const AREAS = [AUTO_MERGE_AREA, MERGE_RECORDS_AREA];

/**
 * The Advanced Duplicates tab (admin guide duplicates.md): Auto-Merge and Merge Records, one tab
 * each, each created only when first opened. Duplicate Manager's More Duplicate Tools opens
 * it, with the area to show as the `panel` page state. Both need Manage BarnCRM Settings, as
 * merging from the review list does; each embedded component keeps its own server check.
 */
export default class AdvancedDuplicates extends LightningElement {
  helpReady = isHelpLoaded('AdminData');

  labels = {
    get title() {
      return helpText('AdminData', 'Core_AdvancedDuplicates_Title');
    },
    get intro() {
      return helpText('AdminData', 'Core_AdvancedDuplicates_Intro');
    },
    autoMerge: AUTO_MERGE,
    mergeRecords: MERGE_RECORDS,
    get noAccess() {
      return helpText('AdminData', 'Core_AdvancedDuplicates_NoAccess');
    }
  };

  activeArea;
  /** The areas opened so far; an area stays loaded once opened. */
  opened = {};

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp('AdminData').then(() => {
        this.helpReady = true;
      });
    }
    if (!this.activeArea && this.hasAnyArea) {
      this.open(AUTO_MERGE_AREA);
    }
  }

  /** The area a link names in the page state (`c__panel`, or the namespace's own prefix). */
  @wire(CurrentPageReference)
  wiredPageReference(reference) {
    const state = (reference && reference.state) || {};
    const key = Object.keys(state).find((name) => name.endsWith('__panel'));
    const wanted = key ? state[key] : undefined;
    if (this.hasAnyArea && AREAS.includes(wanted)) {
      this.open(wanted);
    }
  }

  get hasAnyArea() {
    return Boolean(canManageSettings);
  }

  get autoMergeOpened() {
    return Boolean(this.opened[AUTO_MERGE_AREA]);
  }

  get mergeRecordsOpened() {
    return Boolean(this.opened[MERGE_RECORDS_AREA]);
  }

  open(name) {
    this.activeArea = name;
    if (!this.opened[name]) {
      this.opened = { ...this.opened, [name]: true };
    }
  }

  handleActive(event) {
    this.open(event.target.value);
  }
}

import { LightningElement, api } from 'lwc';
import SAVE from '@salesforce/label/c.Core_Kit_Save';
import DISCARD from '@salesforce/label/c.Core_Kit_Discard';
import UNSAVED_ONE from '@salesforce/label/c.Core_Kit_UnsavedOne';
import UNSAVED_MANY from '@salesforce/label/c.Core_Kit_UnsavedMany';

/**
 * The save footer of a settings form, docked to the bottom of the screen while anything is
 * unsaved: how many changes are waiting, Discard and Save. With nothing unsaved it shows
 * nothing, but its live region stays so the count is announced when the first change is made.
 *
 * The caller counts its own changes into `dirty-count` and handles `save` and `discard`. While
 * anything is unsaved, closing or reloading the browser tab asks the person first.
 */
export default class BarnSaveBar extends LightningElement {
  /** How many settings have changed since the last save. */
  @api dirtyCount = 0;
  /** True while the caller saves; both buttons wait. */
  @api saving = false;
  /**
   * Optional: the caller's own words for what is unsaved, shown instead of the count (BarnCRM
   * Settings says which section the changes are in). Left blank, the bar counts as before.
   */
  @api message;
  /** Optional: the save button's words. Left blank, it reads Save. */
  @api saveLabel;
  /**
   * Optional: true shows the bar (with Save, no Discard) even with nothing unsaved, for a caller
   * whose Save has something to do anyway, such as keeping defaults. Leaves the leave-page
   * warning off: nothing is lost by leaving.
   */
  @api actionable = false;

  labels = { save: SAVE, discard: DISCARD };

  get saveText() {
    return this.saveLabel || this.labels.save;
  }

  get isShown() {
    return this.isDirty || this.actionable === true;
  }

  connectedCallback() {
    this.beforeUnload = (event) => {
      if (this.isDirty) {
        event.preventDefault();
        event.returnValue = '';
      }
    };
    window.addEventListener('beforeunload', this.beforeUnload);
  }

  disconnectedCallback() {
    window.removeEventListener('beforeunload', this.beforeUnload);
  }

  get isDirty() {
    return Number(this.dirtyCount) > 0;
  }

  get barClass() {
    return this.isShown ? 'savebar' : 'slds-assistive-text';
  }

  get countText() {
    if (!this.isShown) {
      return '';
    }
    if (this.message) {
      return this.message;
    }
    const count = Number(this.dirtyCount);
    return count === 1 ? UNSAVED_ONE : UNSAVED_MANY.replace('{0}', count);
  }

  handleSave() {
    this.dispatchEvent(new CustomEvent('save'));
  }

  handleDiscard() {
    this.dispatchEvent(new CustomEvent('discard'));
  }
}

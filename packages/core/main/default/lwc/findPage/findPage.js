import { LightningElement } from 'lwc';
import TITLE from '@salesforce/label/c.Core_Find_Title';
import { toolIsOn } from 'c/toolOffPanel';

/** The Find tab: Find itself, or a short "this tool is off" panel while Data Manager is off. */
export default class FindPage extends LightningElement {
  title = TITLE;
  toolOff = false;

  connectedCallback() {
    toolIsOn('DataManager').then((on) => {
      this.toolOff = !on;
    });
  }
}

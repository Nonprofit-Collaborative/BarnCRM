import { LightningElement, api } from 'lwc';

// Stands in for c/jobHistory in the Job History page tests, which check only what surrounds it.
export default class JobHistory extends LightningElement {
  @api embedded = false;
}

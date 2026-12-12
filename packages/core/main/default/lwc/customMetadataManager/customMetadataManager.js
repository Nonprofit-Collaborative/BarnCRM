import { LightningElement } from 'lwc';
import getTypes from '@salesforce/apex/CustomMetadataManagerController.getTypes';
import saveRow from '@salesforce/apex/CustomMetadataManagerController.saveRow';
import setArchived from '@salesforce/apex/CustomMetadataManagerController.setArchived';
import getOutcome from '@salesforce/apex/CustomMetadataManagerController.getOutcome';

import ADD from '@salesforce/label/c.Core_CmdtManager_AddButton';
import EDIT from '@salesforce/label/c.Core_CmdtManager_EditAction';
import ARCHIVE from '@salesforce/label/c.Core_CmdtManager_ArchiveAction';
import RESTORE from '@salesforce/label/c.Core_CmdtManager_RestoreAction';
import SAVE from '@salesforce/label/c.Core_Kit_Save';
import CANCEL from '@salesforce/label/c.Core_CmdtManager_CancelButton';
import NAME from '@salesforce/label/c.Core_CmdtManager_NameField';
import STATUS from '@salesforce/label/c.Core_ImportRow_StatusLabel';
import IN_USE from '@salesforce/label/c.Core_CmdtManager_StatusInUse';
import ARCHIVED from '@salesforce/label/c.Core_CmdtManager_StatusArchived';
import OWN_HEADING from '@salesforce/label/c.Core_CmdtManager_OwnHeading';
import SHIPPED_HEADING from '@salesforce/label/c.Core_CmdtManager_ShippedHeading';
import NEW_TITLE from '@salesforce/label/c.Core_CmdtManager_NewTitle';
import EDIT_TITLE from '@salesforce/label/c.Core_CmdtManager_EditTitle';
import CHECK_AGAIN from '@salesforce/label/c.Core_SuiteChoice_CheckAgain';
import TURN_OFF from '@salesforce/label/c.Core_ModuleManager_TurnOffButton';
import TURN_ON from '@salesforce/label/c.Core_ModuleManager_TurnOnButton';
import OFF from '@salesforce/label/c.Core_Feature_Off';
import { bodyMessage } from 'c/findCsv';
import { helpText, isHelpLoaded, loadHelp } from 'c/barnHelpText';

const POLL_INTERVAL_MS = 3000;
const POLL_ATTEMPTS = 20;

/** A row's status: Off for a shipped row turned off, otherwise In use or Archived. */
function statusOf(row, shippedSwitch) {
  if (!row.archived) {
    return IN_USE;
  }
  return row.shipped && shippedSwitch ? OFF : ARCHIVED;
}

/** What the page says once a shipped row is turned off or on. */
function appliedMessage(turnedOff, label) {
  const text = turnedOff
    ? helpText('Core', 'Core_CmdtManager_TurnedOff')
    : helpText('Core', 'Core_CmdtManager_TurnedOn');
  return text.replace('{0}', label);
}

/**
 * The Custom metadata page in BarnCRM Settings: the organization's own rows of each editable
 * list, which it can add, edit, archive and restore, above the rows BarnCRM ships, which it
 * can only read, or archive where the type allows it. Saving is a metadata deployment, so the
 * page waits on its outcome.
 * A shipped relationship type is turned off and on through a setting instead, saved at once.
 *
 */
export default class CustomMetadataManager extends LightningElement {
  helpReady = isHelpLoaded('Core');

  types = [];
  form;
  statusMessage;
  errorMessage;
  busy = false;
  pending;
  pollTimer;

  labels = {
    add: ADD,
    save: SAVE,
    cancel: CANCEL,
    name: NAME,
    ownHeading: OWN_HEADING,
    get ownEmpty() {
      return helpText('Core', 'Core_CmdtManager_OwnEmpty');
    },
    shippedHeading: SHIPPED_HEADING,
    checkAgain: CHECK_AGAIN,
    get shippedNeedsSettings() {
      return helpText('Core', 'Core_CmdtManager_ShippedSwitchNeedsSettings');
    }
  };

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp('Core').then(() => {
        this.helpReady = true;
      });
    }
    this.load();
  }

  disconnectedCallback() {
    this.stopPolling();
  }

  async load() {
    try {
      this.types = (await getTypes()) || [];
      this.errorMessage = undefined;
    } catch (error) {
      this.errorMessage = bodyMessage(error, helpText('Core', 'Core_CmdtManager_LoadError'));
    }
  }

  get sections() {
    return this.types.map((type) => {
      const columns = [
        { label: NAME, fieldName: 'label' },
        ...type.fields.map((field) => ({ label: field.label, fieldName: field.apiName })),
        { label: STATUS, fieldName: 'statusText' }
      ];
      const rows = type.rows.map((row) => ({
        ...row.values,
        developerName: row.developerName,
        label: row.label,
        shipped: row.shipped,
        archived: row.archived,
        statusText: statusOf(row, type.shippedSwitch)
      }));
      const own = rows.filter((row) => !row.shipped);
      // Turning a shipped row off or on changes a BarnCRM setting, which also needs Manage
      // BarnCRM Settings: without it the shipped rows offer no action and say why.
      const switchBlocked = Boolean(type.shippedSwitch) && type.canSwitchShipped === false;
      return {
        ...type,
        switchBlocked,
        ownColumns: [
          ...columns,
          { type: 'action', typeAttributes: { rowActions: this.rowActions } }
        ],
        // A shipped row can only be archived or restored, and only where its type allows it.
        shippedColumns:
          type.shippedArchivable && !switchBlocked
            ? [
                ...columns,
                {
                  type: 'action',
                  typeAttributes: {
                    rowActions: type.shippedSwitch
                      ? this.shippedSwitchActions
                      : this.shippedRowActions
                  }
                }
              ]
            : columns,
        ownRows: own,
        hasOwnRows: own.length > 0,
        shippedRows: rows.filter((row) => row.shipped),
        showForm: Boolean(this.form) && this.form.typeName === type.typeName
      };
    });
  }

  shippedRowActions = (row, done) => {
    done([
      row.archived ? { label: RESTORE, name: 'restore' } : { label: ARCHIVE, name: 'archive' }
    ]);
  };

  // A shipped row whose type is switched by a setting: Turn Off or Turn On, saved at once.
  shippedSwitchActions = (row, done) => {
    done([
      row.archived ? { label: TURN_ON, name: 'restore' } : { label: TURN_OFF, name: 'archive' }
    ]);
  };

  // A function, so each row offers Archive or Restore as fits it.
  rowActions = (row, done) => {
    done([
      { label: EDIT, name: 'edit' },
      row.archived ? { label: RESTORE, name: 'restore' } : { label: ARCHIVE, name: 'archive' }
    ]);
  };

  get formTitle() {
    if (!this.form) {
      return '';
    }
    return this.form.developerName ? EDIT_TITLE.replace('{0}', this.form.originalLabel) : NEW_TITLE;
  }

  get formFields() {
    if (!this.form) {
      return [];
    }
    return this.form.fields.map((field) => ({
      ...field,
      value: this.form.values[field.apiName] || '',
      isChoice: Array.isArray(field.choices),
      isLong: !Array.isArray(field.choices) && field.isLong,
      isText: !Array.isArray(field.choices) && !field.isLong
    }));
  }

  get disabled() {
    return this.busy;
  }

  handleAdd(event) {
    this.openForm(event.target.dataset.type, null);
  }

  handleRowAction(event) {
    const typeName = event.target.dataset.type;
    const row = event.detail.row;
    const action = event.detail.action.name;
    if (action === 'edit') {
      this.openForm(typeName, row);
    } else {
      const archiving = action === 'archive';
      this.start(
        typeName,
        row.label,
        setArchived({ typeName, developerName: row.developerName, archived: archiving }),
        archiving
      );
    }
  }

  openForm(typeName, row) {
    const type = this.types.find((candidate) => candidate.typeName === typeName);
    const values = {};
    type.fields.forEach((field) => {
      values[field.apiName] = row ? row[field.apiName] : '';
    });
    this.form = {
      typeName,
      fields: type.fields,
      developerName: row ? row.developerName : null,
      originalLabel: row ? row.label : '',
      label: row ? row.label : '',
      values
    };
    this.errorMessage = undefined;
    this.statusMessage = undefined;
  }

  handleNameChange(event) {
    this.form = { ...this.form, label: event.detail.value };
  }

  handleFieldChange(event) {
    const values = { ...this.form.values, [event.target.dataset.field]: event.detail.value };
    this.form = { ...this.form, values };
  }

  handleCancel() {
    this.form = undefined;
  }

  handleSave() {
    const form = this.form;
    this.start(
      form.typeName,
      form.label,
      // JSON text: a namespaced org fills an Apex-class parameter with empty values.
      saveRow({
        typeName: form.typeName,
        inputJson: JSON.stringify({
          developerName: form.developerName,
          label: form.label,
          values: form.values
        })
      })
    ).then((started) => {
      if (started) {
        this.form = undefined;
      }
    });
  }

  handleCheckAgain() {
    this.load();
    if (this.pending) {
      this.poll(this.pending.jobId, this.pending.label, 1);
    }
  }

  async start(typeName, label, request, archiving) {
    this.busy = true;
    this.errorMessage = undefined;
    try {
      const jobId = await request;
      if (!jobId) {
        // No deployment: a shipped row turned off or on, already saved.
        this.finish(appliedMessage(archiving, label), undefined);
        this.load();
        return true;
      }
      this.pending = { jobId, label };
      this.statusMessage = helpText('Core', 'Core_CmdtManager_Saving');
      this.poll(jobId, label, POLL_ATTEMPTS);
      return true;
    } catch (error) {
      this.busy = false;
      this.errorMessage = bodyMessage(error, helpText('Core', 'Core_CmdtManager_LoadError'));
      return false;
    }
  }

  poll(jobId, label, attemptsLeft) {
    this.stopPolling();
    // eslint-disable-next-line @lwc/lwc/no-async-operation
    this.pollTimer = setTimeout(async () => {
      this.pollTimer = undefined;
      let outcome;
      try {
        outcome = await getOutcome({ deploymentId: jobId });
      } catch (error) {
        this.finish(undefined, bodyMessage(error, helpText('Core', 'Core_CmdtManager_LoadError')));
        return;
      }
      if (outcome.status === 'Succeeded') {
        this.finish(helpText('Core', 'Core_CmdtManager_Saved').replace('{0}', label), undefined);
        this.load();
      } else if (outcome.status === 'Failed') {
        this.finish(undefined, outcome.message);
      } else if (attemptsLeft > 1) {
        this.poll(jobId, label, attemptsLeft - 1);
      } else {
        this.busy = false;
        this.statusMessage = helpText('Core', 'Core_CmdtManager_StillSaving');
      }
    }, POLL_INTERVAL_MS);
  }

  finish(status, error) {
    this.pending = undefined;
    this.busy = false;
    this.statusMessage = status;
    this.errorMessage = error;
  }

  stopPolling() {
    if (this.pollTimer) {
      clearTimeout(this.pollTimer);
      this.pollTimer = undefined;
    }
  }
}

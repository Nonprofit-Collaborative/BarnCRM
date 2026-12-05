import { LightningElement, api } from 'lwc';
import { createRecord, deleteRecord } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getSpeakers from '@salesforce/apex/EventSpeakersController.getSpeakers';
import removeSpeaker from '@salesforce/apex/EventSpeakersController.removeSpeaker';
import { format, messageFrom } from 'c/findCsv';
import { badgeWord } from 'c/barnFormat';
import { helpText, isHelpLoaded, loadHelp } from 'c/barnHelpText';
import EventRecordModal from 'c/eventRecordModal';
import SPEAKER from '@salesforce/schema/Event_Speaker__c';
import SESSION_SPEAKER from '@salesforce/schema/Session_Speaker__c';
import SPEAKER_EVENT_FIELD from '@salesforce/schema/Event_Speaker__c.Event__c';
import SPEAKER_CONTACT_FIELD from '@salesforce/schema/Event_Speaker__c.Contact__c';
import ASSIGNMENT_SESSION_FIELD from '@salesforce/schema/Session_Speaker__c.Event_Session__c';
import ASSIGNMENT_SPEAKER_FIELD from '@salesforce/schema/Session_Speaker__c.Event_Speaker__c';
import ASSIGNMENT_ROLE_FIELD from '@salesforce/schema/Session_Speaker__c.Role__c';
import HEADLINE_FIELD from '@salesforce/schema/Event_Speaker__c.Headline__c';
import STATUS_FIELD from '@salesforce/schema/Event_Speaker__c.Status__c';
import BIO_FIELD from '@salesforce/schema/Event_Speaker__c.Bio__c';
import TRAVEL_NEEDS_FIELD from '@salesforce/schema/Event_Speaker__c.Travel_Needs__c';
import AV_NEEDS_FIELD from '@salesforce/schema/Event_Speaker__c.AV_Needs__c';
import HEADSHOT_URL_FIELD from '@salesforce/schema/Event_Speaker__c.Headshot_URL__c';
import LINKEDIN_URL_FIELD from '@salesforce/schema/Event_Speaker__c.LinkedIn_URL__c';
import WEBSITE_URL_FIELD from '@salesforce/schema/Event_Speaker__c.Website_URL__c';
import AGREEMENT_SIGNED_FIELD from '@salesforce/schema/Event_Speaker__c.Agreement_Signed__c';
import SLIDES_RECEIVED_FIELD from '@salesforce/schema/Event_Speaker__c.Slides_Received__c';
import DRY_RUN_DONE_FIELD from '@salesforce/schema/Event_Speaker__c.Dry_Run_Done__c';
import BarnConfirmModal from 'c/barnConfirmModal';

import SPEAKERS from '@salesforce/label/c.Events_EventTab_Speakers';
import ADD_SPEAKER from '@salesforce/label/c.Events_Speakers_AddSpeaker';
import ADD_TO_SESSION from '@salesforce/label/c.Events_Speakers_AddToSession';
import EDIT from '@salesforce/label/c.Core_CmdtManager_EditAction';
import REMOVE from '@salesforce/label/c.Core_Find_Remove';
import SAVE from '@salesforce/label/c.Core_Kit_Save';
import CANCEL from '@salesforce/label/c.Core_CmdtManager_CancelButton';
import ACTIONS from '@salesforce/label/c.Core_Shared_Actions';
import ACTIONS_FOR from '@salesforce/label/c.Core_HouseholdMembersPanel_ActionsFor';

const HELP_PACKAGES = ['Events'];
// From schema imports, so the form carries the namespace once it is set.
const SPEAKER_FIELDS = [
  'Name',
  ...[
    HEADLINE_FIELD,
    STATUS_FIELD,
    BIO_FIELD,
    TRAVEL_NEEDS_FIELD,
    AV_NEEDS_FIELD,
    HEADSHOT_URL_FIELD,
    LINKEDIN_URL_FIELD,
    WEBSITE_URL_FIELD,
    AGREEMENT_SIGNED_FIELD,
    SLIDES_RECEIVED_FIELD,
    DRY_RUN_DONE_FIELD
  ].map((field) => field.fieldApiName)
];
const STATUS_WORDS = {
  Invited: 'pending',
  Confirmed: 'active',
  Declined: 'closed',
  Cancelled: 'inactive'
};

/**
 * The Speakers tab of the event page: the event's speakers, each a Core person picked
 * here, with their headline, status and the sessions they are in. Add to Session puts a speaker
 * in a session with a role; removing a speaker removes their assignments first.
 */
export default class EventSpeakers extends LightningElement {
  @api recordId;

  helpReady = isHelpLoaded(HELP_PACKAGES);
  data;
  isLoading = true;
  errorMessage;
  busy = false;
  /** The speaker whose Add to Session form is open, with its choices. */
  assigning;

  labels = {
    speakers: SPEAKERS,
    addSpeaker: ADD_SPEAKER,
    addToSession: ADD_TO_SESSION,
    save: SAVE,
    cancel: CANCEL,
    actions: ACTIONS,
    get intro() {
      return helpText('Events', 'Events_Speakers_Intro');
    },
    get empty() {
      return helpText('Events', 'Events_Speakers_Empty');
    },
    get emptyHeading() {
      return helpText('Events', 'Events_Speakers_EmptyHeading');
    }
  };

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp(HELP_PACKAGES).then(() => {
        this.helpReady = true;
      });
    }
    this.load();
  }

  async load() {
    this.isLoading = true;
    try {
      this.data = await getSpeakers({ eventId: this.recordId });
      this.errorMessage = undefined;
    } catch (error) {
      this.errorMessage = messageFrom(error, helpText('Events', 'Events_Speakers_LoadFailed'));
      this.data = undefined;
    } finally {
      this.isLoading = false;
    }
  }

  get fieldLabels() {
    return (this.data && this.data.fieldLabels) || {};
  }

  get canAdd() {
    return Boolean(this.data && this.data.canAdd);
  }

  get hasError() {
    return Boolean(this.errorMessage);
  }

  get rows() {
    const speakers = (this.data && this.data.speakers) || [];
    return speakers.map((speaker) => {
      const items = [{ label: EDIT, value: 'edit' }];
      if (this.data.canAssign && this.data.sessions.length) {
        items.push({ label: ADD_TO_SESSION, value: 'assign' });
      }
      items.push({ label: REMOVE, value: 'remove' });
      return {
        ...speaker,
        href: speaker.contactId ? `/lightning/r/${speaker.contactId}/view` : null,
        statusWord: badgeWord(STATUS_WORDS, speaker.status),
        // The average over every rating of the sessions the speaker is in.
        ratingText: speaker.ratingCount
          ? helpText(
              'Events',
              'Events_Speakers_Rated',
              Number(speaker.averageRating).toFixed(1),
              speaker.ratingCount
            )
          : '',
        // Agreement signed, slides received and dry run done.
        checklistText: helpText('Events', 'Events_Speakers_Checklist', speaker.checklistDone || 0),
        menuLabel: format(ACTIONS_FOR, speaker.name),
        menuItems: items,
        isAssigning: Boolean(this.assigning && this.assigning.speakerId === speaker.id),
        assignments: speaker.assignments.map((assignment) => ({
          ...assignment,
          text: `${assignment.sessionName} (${assignment.role})`,
          removeLabel: `${REMOVE}: ${assignment.sessionName}`
        }))
      };
    });
  }

  get hasRows() {
    return this.rows.length > 0;
  }

  get showEmpty() {
    return !this.isLoading && !this.hasError && Boolean(this.data) && !this.hasRows;
  }

  get sessionOptions() {
    return (this.data && this.data.sessions) || [];
  }

  get roleOptions() {
    return (this.data && this.data.roles) || [];
  }

  get cannotAssign() {
    return this.busy || !this.assigning || !this.assigning.sessionId;
  }

  /**
   * Picking a person adds them as a speaker at once, named after them. Saved as the user
   * through Lightning Data Service.
   */
  async handlePick(event) {
    const contactId = event.detail.recordId;
    if (!contactId) {
      return;
    }
    const picker = event.target;
    await this.run(async () => {
      await createRecord({
        apiName: SPEAKER.objectApiName,
        fields: {
          [SPEAKER_EVENT_FIELD.fieldApiName]: this.recordId,
          [SPEAKER_CONTACT_FIELD.fieldApiName]: contactId
        }
      });
      if (picker && typeof picker.clearSelection === 'function') {
        picker.clearSelection();
      }
    });
  }

  handleMenu(event) {
    const speaker = this.rows.find((row) => row.id === event.target.dataset.id);
    if (!speaker) {
      return;
    }
    const value = event.detail.value;
    if (value === 'assign') {
      this.assigning = {
        speakerId: speaker.id,
        sessionId: null,
        role: this.roleOptions.length ? this.roleOptions[0].value : null
      };
    } else if (value === 'remove') {
      this.confirmRemove(speaker);
    } else {
      this.edit(speaker);
    }
  }

  handleSession(event) {
    this.assigning = { ...this.assigning, sessionId: event.detail.value };
  }

  handleRole(event) {
    this.assigning = { ...this.assigning, role: event.detail.value };
  }

  handleAssignCancel() {
    this.assigning = undefined;
  }

  async handleAssignSave() {
    const { speakerId, sessionId, role } = this.assigning;
    await this.run(async () => {
      await createRecord({
        apiName: SESSION_SPEAKER.objectApiName,
        fields: {
          [ASSIGNMENT_SESSION_FIELD.fieldApiName]: sessionId,
          [ASSIGNMENT_SPEAKER_FIELD.fieldApiName]: speakerId,
          [ASSIGNMENT_ROLE_FIELD.fieldApiName]: role
        }
      });
      this.assigning = undefined;
    });
  }

  async handleUnassign(event) {
    const assignmentId = event.currentTarget.dataset.id;
    await this.run(() => deleteRecord(assignmentId));
  }

  async edit(speaker) {
    const saved = await EventRecordModal.open({
      label: `${EDIT}: ${speaker.name}`,
      size: 'small',
      objectApiName: SPEAKER.objectApiName,
      recordId: speaker.id,
      fields: SPEAKER_FIELDS
    });
    if (saved) {
      await this.load();
    }
  }

  async confirmRemove(speaker) {
    const confirmed = await BarnConfirmModal.open({
      label: `${REMOVE}: ${speaker.name}`,
      message: helpText('Events', 'Events_Speakers_RemoveConfirm', speaker.name),
      confirmLabel: REMOVE,
      cancelLabel: CANCEL,
      confirmVariant: 'destructive',
      size: 'small'
    });
    if (confirmed) {
      await this.run(() => removeSpeaker({ speakerId: speaker.id }));
    }
  }

  /** Runs a change, then reloads; a refusal shows in a toast in plain words. */
  async run(change) {
    this.busy = true;
    try {
      await change();
    } catch (error) {
      this.dispatchEvent(
        new ShowToastEvent({
          title: messageFrom(error, helpText('Events', 'Events_Shared_NotSaved')),
          variant: 'error'
        })
      );
    } finally {
      this.busy = false;
    }
    await this.load();
  }
}

# BarnCRM Events

## Purpose

Events the organization runs, from an evening talk to a community conference: the event itself,
its ticket types and promo codes, its tracks, sessions and agenda, and its speakers. Registrations, call for speakers, sponsorship, check-in
and reminders are covered below.

## Depends on

- BarnCRM Core

Nothing in this package references Volunteers, Fundraising, Grants, Programs, Form Builder or Portal
Builder; those links go through Core extension points. No Campaign is
used. Paid registration reaches the optional BarnCRM Payments module only by name:
`EventPayments` builds `PaymentsApi` with `NamespaceUtil.build`, and Payments builds
`EventPaymentListener` by the name stored on each payment, so neither package depends on the other.

## Contents

- Objects: `Event__c`.
- The **Event Calendar** tab (`eventCalendar`, tab `Events_Calendar`): month, week and list views,
  filters and an `.ics` download per entry, with the framework-free `eventCalendarModel` and the
  thin controller `EventCalendarController`.
- The **Events** page (`eventsHome`, tab `Events_Home`) with New Event and Repeat Event
  (`eventRepeatModal`), the framework-free module `eventsModel` and the thin controller
  `EventsHomeController`.
- The event record page `Event_Record_Page`: Core's header, main and sidebar template with tabs,
  assigned as `Event__c`'s org default.
- App `BarnCRM_Events` (BarnCRM Events, logo `BarnCRM_Patch_Events_Logo`), visible through the Events
  permission sets; every org gets it. The app
  lists every tab itself, so the catalog row's tabs join no other app.
- Registrations: `Event_Registration__c` (Private) and `Event_Attendee__c`, the Registrations tab (`eventRegistrations`, `eventRegistrationsModel`,
  `EventRegistrationsController`), `EventRegistrationService` with `EventPersonMatcher` (Core's
  shared `PersonMatcher`, the one Form Builder calls, household-aware) and `EventPricing`, and `EventFormAttachment`, Core's form seam
  (`FormAttachmentExtensions`), used only when Form Builder is installed.
- Reminders, follow-ups and No-Show: the Events settings (shared with the notice templates), registered by
  `Setting_Module.Events` with their Setting Definitions (section Events, shipped defaults), `EventsSettings`, the nightly step `EventEmailScheduler` given to
  Core through `EventsNightlyJobProvider` (`NightlyJobs.PROVIDER_CLASSES`), `EventEmailBatch` and
  `EventEmailService`; templates in the `BarnCRM_Events` email folder.
- Summit Events: `SummitEventsAdapter` (dynamic SOQL by object name, no dependency),
  `SummitEventsBatch` and the 7:15 AM step `SummitEventsScheduler`, listed only when Summit Events
  is installed; `External_Key__c` on `Event__c` and `Event_Registration__c`.
- Permission sets Events Admin, Staff and Read Only, given by role through `EventsAccessSync`;
  install steps in `EventsPostInstall`.
- Help and messages in `BarnHelp_Events.json`.

# BarnCRM Corporate Hub

## Purpose

An organization's documents, policies, compliance obligations and contracts: a library of
documents on Salesforce Files,
policy acknowledgments, a compliance calendar with the history of each completed cycle,
agreements with renewal and notice dates, and templates shipped as data. Board governance:
boards and committees,
seats and terms, meetings with attendance, quorum, minutes, motions and votes, disclosures,
action items, self-assessments and an availability poll; members act through the board portal
template. The GDPR set: a record of processing activities, data subject
requests linked to Core's erasure, DPIA review dates and a personal data breach log.

## Depends on

- BarnCRM Core

Nothing here references another module. Files are standard Salesforce Files. Template text is
general guidance, not legal advice.

## Contents

- Objects: `Hub_Document__c` (Library Document), `Policy_Acknowledgment__c`,
  `Compliance_Obligation__c`, `Compliance_Cycle__c`, `Agreement__c`,
  the settings `Corporate_Hub_Settings__c` and its Setting Definition rows (section
  Corporate Hub). Board governance: `Board__c`, `Board_Member__c`, `Board_Meeting__c`,
  `Meeting_Attendee__c`, `Board_Motion__c`, `Board_Vote__c`, `Meeting_Action_Item__c`,
  `Board_Assessment__c` and `Assessment_Answer__c`. Data protection:
  `Processing_Activity__c`, `Data_Subject_Request__c` and `Data_Breach__c`.
- Custom permission `Corporate_Hub_Manage`.
- Apex: `HubPolicy` (versions, reviews, acknowledgments), `HubCompliance` (completing a cycle),
  `HubReminders` (the nightly step, through `CorporateHubNightlyJobProvider`), `HubTemplates`
  (loads the shipped templates once per key), `CorporateHubSettings`, `CorporateHubController`
  (the page and panels), `CorporateHubAccessSync` and `CorporateHubPostInstall`; `HubBoard`
  (seats, meetings, minutes, voting, the poll, action items, self-assessments, giving
  participation by describe), `HubBoardController` (the Board and Meeting panels) and
  `CorporateHubPortalExtension` (the board portal's actions, which Core's
  `PortalActionExtensions` finds by name).
- Static resources: `BarnCorporateHubTemplates` (the template set: obligations Off, policies
  and processing activities Draft) and `BarnHelp_CorporateHub` (help and message text).
- Custom notification type `Corporate_Hub_Reminder` (the bell reminders).
- Lightning components: `corporateHubHome` (the Corporate Hub page), `hubDocumentPanel` (the
  Policy panel), `hubCompleteCycle` (the Compliance panel), `hubBoardPanel` (the Board panel),
  `hubMeetingPanel` (the Meeting panel) and the framework-free `corporateHubModel`; record pages
  `Hub_Document_Record_Page`, `Compliance_Obligation_Record_Page`, `Board_Record_Page` and
  `Board_Meeting_Record_Page`, set as each object's default.
- Reports: report types `Board_Members`, `Meeting_Attendees` and `Policy_Acknowledgments`, four
  reports and the `Board_Governance` dashboard in the folders `BarnCRM_Corporate_Hub`.
- Tabs: Corporate Hub, Library Documents, Compliance Obligations, Agreements, Boards and
  Committees and Board Meetings; Processing Activities, Data Subject Requests and Data Breaches. No app of its own: the catalog
  row's `App_Name__c` is `BarnCRM_Members_Partners` (a Core app, shown by the Corporate Hub
  permission sets), and its `Staff_Tabs__c` (every tab) join it after Memberships' pages.

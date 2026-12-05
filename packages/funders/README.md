# BarnCRM Grants (package folder `funders`)

## Purpose

Funder pipeline (grants applied for and awarded), reporting requirements and deadlines with
reminders, government award fields, multi-year award schedules, restricted fund tracking, the
Grant Calendar, an answer library, requirements linked to Logic Models outcomes, funder report
templates and Grants Home.

## Depends on

- BarnCRM Core

Nothing in this package references Fundraising or Programs: a grant may name a program
and a Giving fund by record identifier (text), resolved by describe only where a `Program__c` or
`Fund__c` object exists.

## Contents

- Objects: `Grant__c`, `Grant_Requirement__c`, and the custom setting `Funders_Settings__c`.
- The **Grant Pipeline** tab (`grantPipeline`), with its framework-free module
  `grantPipelineModel` and the thin controller `GrantPipelineController`; the program picker
  (`grantLinkedRecord`, kind Program, `GrantProgramController`) on the Grant record page.
- The morning reminder job (`GrantReminderScheduler`, `GrantReminderBatch`).
- `Grant_Payment__c`, an award's schedule, with the Award Schedule card (`grantSchedule`,
  framework-free `grantScheduleModel`, `GrantScheduleController`) on the Grant record page.
- `Grant_Fund_Entry__c`, a restricted grant's ledger, kept in step with received payments
  by `GrantPaymentService.syncLedger`; the Fund card (`grantLinkedRecord`, kind Fund, `GrantFundController`,
  `GrantFundService`) on the Grant record page.
- The **Grant Calendar** tab (`grantCalendar`, framework-free `grantCalendarModel`,
  `GrantCalendarController`), reading the same rows as Upcoming Deadlines through
  `GrantDeadlineSelector`.
- `Grant_Answer__c`, the answer library (`grantAnswerLibrary`, framework-free
  `grantAnswerModel`), reading and stamping answers through Lightning Data Service.
- The Logic Models outcomes card on a requirement (`grantOutcomes`, `GrantOutcomeController`,
  `GrantOutcomeService`), resolved by describe only where Logic Models is installed.
- `Funder_Report_Template__c` and its shipped defaults, merged in the browser by the
  Funder Report card (`grantReport`, framework-free `grantReportModel`, `GrantReportController`).
- The **Grants Home** tab (`Funders_Board`, `fundersBoard`, framework-free `fundersBoardModel`,
  `FundersBoardController`).
- Permission sets Grants Admin, Staff and Read Only, given by role through `FundersAccessSync`.

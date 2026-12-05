# BarnCRM Territory Management

## Purpose

Assigns people, households and organizations to territories and owners by rules, with a preview
before anything changes and undo afterwards. Never uses Salesforce's Enterprise
Territory Management, so it runs on a Platform-only org.

## Depends on

- BarnCRM Core

Nothing here references another module. Rules compile through Core's `QueryCompiler`; an Assign
run is a Core data job whose Undo is Core's (`ImportJournalService`, `ImportUndoService`).

## Contents

- Objects: `Territory__c`, `Territory_Rule__c`, `Territory_Member__c`,
  and the lookup `Territory__c` on Account and Contact. Each run is a Core Run Log row
  (`Merge_Journal__c`, Kind Territory Run), listed by the `Territory_Runs` list view.
- Permission sets `Territory_Admin`, `Territory_Staff`, `Territory_Read_Only`, given through
  BarnCRM's roles by `TerritoryAccessSync`.
- Apex: `TerritoryRunBatch` (preview and assign, one kind after another), `TerritoryRouting`
  (owner routing), `TerritoryController` (the page), `TerritoryNightlyJobProvider` (the 5:45 AM
  step, shipped off), `TerritoryAccessSync`, `TerritoryPostInstall`.
- The Territory Management tab and page (`territoryManager`, `territoryModel`), help text in
  `BarnHelp_Territory`.

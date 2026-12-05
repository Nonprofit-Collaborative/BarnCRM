# BarnCRM Component Builder

## Purpose

Admins build their own Lightning components on a drag-and-drop grid and place them on record,
app and home pages. A component
is a `Built_Component__c` record holding a JSON definition; one packaged component,
`lwcBuilderRenderer` (BarnCRM Built Component), draws it as the viewing user. Nothing is
generated or deployed at run time.

## Depends on

- BarnCRM Core

## Contents

- Objects: `Built_Component__c`, settings `LWC_Builder_Settings__c`.
- Apex: `LwcBuilderController` (the builder's list and save; the renderer's component, list,
  chart and permission reads, all user mode), `LwcBuilderComponentPicklist` (the App Builder
  property), `LwcBuilderPostInstall`, `LwcBuilderAccessSync`.
- LWC: `lwcBuilderModel` (framework-free definition logic, chart layout and source export), `lwcBuilderStudio`
  (the Component Builder tab), `lwcBuilderRenderer` (BarnCRM Built Component), `lwcBuilderBlock`,
  `lwcBuilderExportKit` (the exported controller, test, helpers and chart styles, as text).
- Permission sets: `LWC_Builder_Admin`, `LWC_Builder_Staff`, `LWC_Builder_Read_Only`.
- Help text: `BarnHelp_LwcBuilder`.

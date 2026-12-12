# Projects

## What It Does

BarnCRM Projects is an optional module, in both editions, for running projects of any
kind: a Salesforce implementation (your own BarnCRM rollout, or one you run for a client), a
program launch, internal work or client work.

- **Projects**: type, status, client organization and contact, start and target dates,
  owner and a description. Percent Complete counts the tasks that are done.
- **Phases, tasks and milestones**: phases such as Discovery or Build, tasks with an
  owner, dates, an estimate and a status, and milestones (a task marked Milestone, such as
  Go-Live). The project page shows each phase's progress on a timeline.
- **Templates**: a shipped Salesforce Implementation template (Discovery, Design, Build,
  Data Migration, Testing, Training and Go-Live) and a Program Launch template, and any project
  of your own marked Is Template.
- **Time and budgets**: time entries (billable or not), people assigned to a project
  with a role and planned hours, budget hours and amount against actual hours and cost,
  utilization by person, and a CSV of billable time for your own accounting or invoicing system.
- **Health and status updates**: each active project is On Track, At Risk or Off Track
  by a rule you tune, with its reasons; a status update drafted from the project for you to edit;
  a Projects at Risk card for any home page; and four reports.
- **PSA**: rate cards, timesheets and approvals, expenses,
  resource management, invoices (with Pay Online through Payments when it is on),
  financials and recognized revenue, and change requests, shown only while **Allow professional services tools** is on
  (off by default), each behind its own setting and off until you turn it on. Requests stay
  available either way. See [Projects PSA](projects-psa.md).

## Install and Turn On

1. Install BarnCRM Projects from BarnCRM Settings, **Modules** (both editions).
2. Turn it on in the same list. Install leaves it off.
3. BarnCRM Admin holders get Projects Admin, the Team Member and Fundraising Staff roles get
   Projects Staff, and Read Only gets Projects Read Only (see [Access](access.md) for when; **Finish
   Setup** gives them at once).
4. The Project Rates and Project Invoices tabs appear in BarnCRM Admin
   Console, before Error Log.
5. The **BarnCRM Projects** app appears in the App Launcher for everyone with a Projects
   permission set: Projects Home, Timesheet, Approvals, Requests, Projects, Time Entries,
   Project Expenses, Project Resources, Staffing, Project Rates, Project Invoices,
   Reports and Error Log. Every org gets it (see
   [The Module Apps](barncrm-app.md#the-module-apps)).

## A Five-Minute Walkthrough

Do this as Maria, with the module on and the sample data loaded (**Load Sample Data** in
BarnCRM Settings).

1. Open the App Launcher, search for `BarnCRM Projects` and open it. **Projects Home** shows
   the figures row: **Active Projects**, **My Open Tasks**, **Hours This Month** and, with
   Requests on, **Open Requests**.
2. Click **Active Projects** and open Volunteer Program Launch. The health badge reads At Risk
   and lists its reasons. Click **Refresh Health** to recalculate it.
3. In one of its phases, click **Add Task**, name the task and save it. Use the status menu on
   a task to set it to Done. The task's Completed Date is stamped and the percent complete
   goes up.
4. Click **Log Time**, enter 2 hours for today, leave it billable and save. The Actual Hours
   on the project page go up by 2.
5. Click **Draft Status Update**. A dated Project Status Update is written with the health,
   percent complete and hours, what was done, what is due in the next 14 days and the risks.
   Edit it.
6. Go back to Projects Home and open **New Project From Template**. Choose **Program Launch**
   and enter a start date. The new project has the phases Plan, Prepare, Launch and Review, with
   every task Not Started and no person on any of them.

## Access

| Permission set | Who gets it | What it allows |
|---|---|---|
| Projects Admin | BarnCRM Admin holders | Everything, including delete and **Manage Projects** (Export Billable Time) |
| Projects Staff | Team Member and Fundraising Staff roles | Create and edit projects, phases, tasks, assignments, time entries and status updates; no delete |
| Projects Read Only | Read Only role | Read everything |

Projects are shared Public Read/Write so a team can work together. To keep client projects
private, set the Project object's sharing to Private in Setup and share projects with a public
group or role; phases, tasks, time and updates follow their project.

## Settings

BarnCRM Settings, **Projects**:

| Setting | Default | What it does |
|---|---|---|
| Track time and budgets | On | Shows Log Time and the budget lines on the project page, and Utilization and Export Billable Time on Projects Home. Turn it off to use projects for planning only. |
| Days a task is late before At Risk | 7 | How many days past due an open task must be before its project is At Risk (1 to 365). |
| Budget hours used before At Risk (%) | 90 | The share of Budget Hours that, once used, makes a project At Risk (1 to 100). |
| Standard weekly hours per person | 40 | One person's working hours in a week, for utilization (1 to 168). |

Each setting's description in BarnCRM Settings explains it. The health check is a step of
[BarnCRM Nightly Jobs](nightly-jobs.md) (6:40 AM), switched off on the **Nightly Jobs** panel.

## Projects, Phases and Tasks

Create a project from **Projects Home**, **New Project From Template**, or with **New** on the
Projects tab. Until the org has a project (templates do not count), Projects Home opens with
**Start Your First Project** for anyone who may create one; its **Start a Project**
button goes to the New Project From Template form. After that, Projects Home has **New Project**
in its header (for anyone who may create projects) and a figures row, each opening its list:
**Active Projects** (templates left out), **My Open Tasks**, **Open Requests** (with Requests on)
and **Hours This Month** (with time tracking on, rejected hours left out). A project's page shows:

- the health badge and its reasons, with **Refresh Health**;
- progress: tasks done of tasks, the percent complete, and, with time tracking on, Estimated,
  Actual and Budget Hours and the cost against the Budget Amount;
- each phase with its dates as a bar on the project's timeline, its progress and its tasks;
- **Add Task** in a phase, a status menu on each task (Done stamps Completed Date), and the
  milestone flag;
- **Log Time** and **Draft Status Update**.

Phases and tasks can also be edited in their related lists. A task's phase must be on the same
project. Status values: Planned, Active, On Hold, Completed and Cancelled for a project; Not
Started, In Progress, Blocked, Done and Cancelled for a task.

## Templates

**New Project From Template** lists the shipped templates first, then your own.

- **Salesforce Implementation**: Discovery, Design, Build, Data Migration, Testing, Training and
  Go-Live, with tasks such as stakeholder interviews, data mapping, user acceptance testing and
  the Go-Live milestone, about 14 weeks from the start date.
- **Program Launch**: Plan, Prepare, Launch and Review, about 10 weeks.

To make your own, build a project the way you want it (phases, tasks with dates and estimates,
assignments with roles and planned hours), then check **Is Template**. A new project from it
copies the phases, tasks (as Not Started) and assignment roles (without the person), with every
date moved to the new start date. Template projects never get a health and are left out of the
Active and At Risk lists. Dates move by calendar days, so check weekend dates after copying.

## Time, Assignments and Budgets

- **Log Time** on the project page records hours for a day, optionally on a task, billable or
  not; the Time Entries tab lists every entry. Hours must be more than 0 and at most 24.
- **Assignments** (related list) name a person, their role, planned hours and dates.
- **Budget Hours**, **Budget Amount** and **Hourly Rate** on the project give Actual Cost
  (Actual Hours times the rate) and Remaining Budget. There is one rate per project.
- **Utilization** on Projects Home shows, for a date range, each person's logged and billable
  hours, their planned hours (assignments counted for the days that fall in the range), their
  capacity and the share of it used.
- **Export Billable Time** (Manage Projects) downloads a CSV of billable time in a date range,
  with project, client, task, person, date, hours, rate and amount, and stamps each entry's
  Exported Date so the next export skips it unless you include exported entries. Use the file
  in your accounting or invoicing system.

## Health and Status Updates

An Active project that is not a template is:

- **Off Track** when its Target Date has passed, or its Actual Hours are over its Budget Hours;
- **At Risk** when a milestone is past due, a task is past due by the Days a task is late before At Risk
  or more, or the hours used reach the Budget hours used before At Risk (%) of Budget Hours;
- **On Track** otherwise.

The nightly check covers up to 2,000 projects (Active ones first by target date, plus any with a
health already set). When it reaches 2,000 it writes a warning to the Error Log, and projects
beyond it are not checked that night; use **Refresh Health** on those.

Health Reasons lists each reason. **Draft Status Update** writes a dated Project Status Update
with the health, percent complete and hours, what was done since the last update, what is due in
the next 14 days, and the risks. Edit it, then share the record or print the page.

The **Projects at Risk** card is on Projects Home. To put it on a Lightning home page, open the
home page in the Lightning App Builder and drag **Projects at Risk** onto it.

## Reports

The BarnCRM Projects folder holds Projects at Risk, Overdue Project Tasks, Time by Person This
Month and Billable Time Last Month, on the Projects, Project Tasks and Time Entries report types.

## Common Mistakes

- A project never shows a health: it is not Active, or it is marked Is Template.
- A new project from a template has no people on its tasks: templates copy roles, not people.
  Fill in Assigned To and the assignments.
- Utilization shows nobody: no time was logged in the range, or Track time and budgets is off.

## Sample Data

**Load Sample Data** in BarnCRM Settings also loads four projects: Client Intake
Implementation (active, on track), Volunteer Program Launch (active, at risk), Annual Report
Website Refresh (completed) and Data Migration Planning (planned). They carry phases, tasks and
milestones, about ten time entries (approved, submitted and open, logged by you), three expenses,
three status updates, assignments, a resource row for you and two open resource requests. With
Track requests and issues on it adds three requests; with Track change requests on, two change
requests. Both settings are off by default, so a fresh install loads neither. Recognized revenue
and invoices are not loaded.

**Remove Sample Data** deletes the sample projects with everything on them, the sample resource
and the sample requests. Your own projects, resources and requests stay.

## Removing the Module

Turn it off in BarnCRM Settings, **Modules**: the health check stops and the records stay.
Uninstalling deletes every project, phase, task, assignment, time entry and status update; the
Modules page counts them first.

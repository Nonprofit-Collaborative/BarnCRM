# Projects: Requests and Issues

## What It Does

Requests and issues give your team one place for the things people ask of
it: "the report is wrong", "please add a user", "can you build a form". Staff log a request,
set its priority, assign it, talk it through in comments and resolve it, and turn it into a
project task or a change request when it becomes real work.

It suits a shared-services nonprofit, a fiscal sponsor serving its projects, an operations or IT
team serving program staff, or a consultant serving client nonprofits. It is off until you turn
it on, and it does not need Track time and budgets.

| Part | Needs |
|---|---|
| Staff requests: the Project Requests tab, triage, comments, Create Task and Create Change Request | Track requests and issues |

## Settings

BarnCRM Settings, **Projects** (org-wide; the four due days are in its **Request Due Dates**
box, which shows while **Track requests and issues** is on):

| Setting | Default | What it does |
|---|---|---|
| Track requests and issues | Off | The Project Requests tab and request records. New requests are refused while it is off; saved ones can still be worked. |
| Urgent requests due in (weekdays) | 1 | Weekdays from creation to the due date of an Urgent request (1 to 365). |
| High requests due in (weekdays) | 2 | The same for High. |
| Medium requests due in (weekdays) | 5 | The same for Medium. |
| Low requests due in (weekdays) | 10 | The same for Low. |

The due date is filled in only when it is blank, so staff can always set their own.

## A Five-Minute Walkthrough

Do this as Maria, with the Projects module on and the sample data loaded.

1. In BarnCRM Settings, **Projects**, turn on **Track requests and issues** and save. If the
   sample data was loaded before you turned the setting on, load it again so the sample
   requests appear.
2. Open the **BarnCRM Projects** app and its **Project Requests** tab. The sample requests are listed.
   The **Unassigned** view lists the ones a queue owns.
3. Open a request and set its **Status** to In Progress. Add a comment and leave **Shared With
   Requester** unchecked: it is internal and the requester is not emailed.
4. Add a second comment with **Shared With Requester** checked. When the request has a requester
   with an email address, that comment is emailed to them.
5. On the request panel click **Create Task**. A task named from the subject is added to the
   request's project and linked to the request.
6. Set the **Status** to Resolved. Enter a Resolution first, because the requester is emailed
   it. Save.

## Who Does What

| Permission set | Requests and comments |
|---|---|
| Projects Admin | Create, edit, delete |
| Projects Staff | Create and edit |
| Projects Read Only | Read |

Requests are visible to everyone with Projects access (sharing Read/Write, like projects). If
your requests hold private matters, set the Request object's org-wide default to Private in
Setup, Sharing Settings, and share by owner or queue.

**Assigning.** A request's owner is who works it: a person or a Salesforce queue. Installing
Projects creates a queue named **Requests**; add your team to it in Setup, Queues. For another
shared inbox, create a queue in Setup, Queues, add Request to its objects and add the team. The
Unassigned view of the Project Requests tab lists requests a queue owns.

## A Request's Life

| Status | Meaning |
|---|---|
| New | Not yet looked at. |
| In Progress | Someone is working on it. |
| Waiting on Requester | You asked the requester something. The due date clock pauses: it is not counted Overdue. |
| Resolved | Done, with a resolution the requester is emailed. Needs a Resolution. |
| Closed | Finished; no more work. |
| Cancelled | Withdrawn or not going ahead. |

**Overdue** is checked while a New or In Progress request is past its due date.

**Comments.** A comment is internal unless **Shared With Requester** is checked. Shared comments
are emailed to the requester (when the request has a requester with an email address); internal
ones never leave your staff.

**Linking to work.** On the request panel: **Create Task** adds a task, named from the subject, to
the request's project and links it; **Create Change Request** adds a Draft change request to the
project (needs Track change requests). Time entries have a **Request** field, so time spent on a
request is counted and reported.

**Notifications.** The new owner gets a bell notice when a request is assigned to them by
someone else. The requester gets an email when staff share a comment and when the request is
Resolved.

## Reports

In the BarnCRM Projects folder, on the **Requests** report type: **Open Requests**, **Overdue
Requests** and **Requests Resolved This Month** (with satisfaction).

## Common Mistakes

- **Project Requests tab says requests are off.** Turn on Track requests and issues.
- **Resolved will not save.** Enter a Resolution first: the requester is emailed it.

## Removing the Module

Uninstalling Projects deletes requests and comments with the rest of the module's records.

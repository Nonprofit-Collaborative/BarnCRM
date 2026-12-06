# Stewardship Plans

## What It Does

A stewardship plan is a sequence of follow-up work your organization repeats. Somebody gives
for the first time, and three things should happen: a thank-you call this week, a welcome
packet next week, a check-in call in a month. A plan writes that sequence down once, and
then lays the tasks out for you every time it applies.

BarnCRM can start a plan by itself when a gift arrives or when a pledge begins, or a
person can start one by hand on a donor. Either way, the plan creates ordinary Salesforce tasks, assigned to real
people, with real due dates. Your team works them in the same list they already use.

Three things to hold on to, because they are the questions people ask first:

- **A plan is laid out once, when it starts.** Editing a template later does not reach back
  into plans already running. The tasks are in somebody's list and they have planned their
  week around them.
- **BarnCRM never deletes a task it created.** Cancelling a plan marks the plan
  cancelled and leaves the tasks alone, because a task is a record of somebody's work.
  Closing the leftovers is theirs to do.
- **You close a plan yourself.** BarnCRM does not mark a plan complete when its last
  task closes. See "What this does not do yet" at the end. **Mark Plan Complete** at the
  top of a Running plan's page does it in one click. When you set **Status** to
  Complete or Cancelled, **Completed Date** fills in as today unless you typed one, and it
  clears if you set the plan back to Running.

## How to Set One Up

Everything is in the app. You never open Setup.

Open **BarnCRM Settings**, choose the **Fundraising** section, choose **Open Fundraising
Settings**, and open the **Stewardship Plans** tab (Fundraising Settings is also a tab in **BarnCRM
Admin Console**). The section lists every plan you have written down, how many steps each one lays out, how many
copies of it are running right now, and whether it is switched on.

1. Choose **New Plan** and fill in:
   - a **plan name**, the one your team will recognize, for example "First gift welcome".
     You can rename the plan later: BarnCRM also gives it a hidden key made from this first
     name, which never changes, so it still recognizes the plan after a rename;
   - **what starts it**:
     - **Manual**: nothing starts it automatically. Somebody starts it on a donor.
     - **First gift**: starts when a donor's first gift arrives.
     - **Gift received**: starts on any gift.
     - **Commitment started**: starts when a pledge or recurring gift becomes active,
       either because it was entered active or because somebody turned it on later.
   - a **smallest gift that starts it**, optional, and only for the two gift events. Set it
     to 1000 and the plan waits for a gift of a thousand or more. Leave it empty for any
     gift;
   - a **description**, optional, which is what somebody reads when picking a plan to start
     by hand.
2. Leave **On** unchecked until the steps are in. A plan that is off starts nothing.
3. Choose the plan's name in the list to open its steps, then **Add Step** for each task,
   with:
   - a **subject**, which is the line the assignee sees in their task list. Write it as an
     instruction: "Call to say thank you", not "Thank you";
   - **days after start**, which is how many days after the plan starts the task is due.
     Zero means the day it starts;
   - **assign to**: **Record owner** gives the task to whoever owns the donor record,
     **Plan starter** gives it to whoever started the plan, and **Specific user** gives it
     to one named person every time;
   - a **priority**;
   - **comments**, optional, which become the task's description.
4. Drag a step by its handle, or use **Move Up** and **Move Down**, to put the steps in the
   order they should happen. With a keyboard, focus the step, press Space, use the arrow keys
   and press Enter (Escape cancels). Each move saves straight away and is read out to screen
   readers.
5. Choose **Turn On** in the plan's row when the steps are right.

The page says it where you will read it, and it is worth repeating: editing a plan changes
what starts next. The number in **Running Now** is how many copies of that plan are already
laid out, and none of them changes when you edit it.

## Starting a Plan by Hand

In the BarnCRM Fundraising app, open the person, household or organization and choose **Start
Stewardship Plan**. The window lists every plan that is turned on, whatever starts it, and
shows the description of the one chosen. Choose **Start Plan**. The plan is laid out at once
and appears in the donor's **Stewardship Plans** list. A plan already running on that donor
does not start a second time, and the window says so. Starting a plan needs create access to
stewardship plans (Fundraising Staff Access or Fundraising Admin); a Fundraising Read Only user is told so and
offered no **Start Plan**.

## A Five-Minute Walkthrough

1. Open **BarnCRM Settings**, **Fundraising**, **Open Fundraising Settings**, the **Stewardship
   Plans** tab, and choose **New Plan**.
   Call it "First gift welcome", started by **First gift**, no
   smallest gift. Leave **On** unchecked and save.
2. Choose the plan in the list, then add three steps:
   - "Call to say thank you", 1 day after start, Record owner, High;
   - "Send the welcome packet", 7 days after start, Record owner, Normal;
   - "Check in and ask what drew them to us", 30 days after start, Record owner, Normal.
3. Choose **Turn On** in the plan's row.
4. Record a gift for a donor who has never given before.
5. Open that donor. Under **Stewardship Plans** you will see one running plan, and three
   tasks now sit in the record owner's list, due tomorrow, next week, and next month.
6. Go back to the page. The plan now says **1** under Running now.

## List Views

**Stewardship Plans** has **All Stewardship Plans**, **Running Plans** and **My Stewardship
Plans**. **Stewardship Plan Templates** has **All Plan Templates**, **Active Plan Templates**,
**Inactive Plan Templates** and **Automatic Plan Templates**.

## Common Mistakes

- **Steps added after the plan started.** They do not appear on plans already running.
  Add the step, and the next plan to start gets it.
- **A minimum amount on a manual plan.** BarnCRM refuses this at save. A minimum only
  means something for the two gift events, and left on a manual plan it reads like a
  condition that is quietly never applied.
- **Assign To set to Specific user with nobody named.** Refused at save, for the same
  reason. If the named person later becomes inactive, the task goes to whoever started the
  plan rather than to nobody.
- **Expecting the same plan to run twice on one donor.** It will not, while the first one
  is still running. Mark the running one complete or cancelled first. This is what stops a
  donor getting the same three tasks every time they give.
- **Expecting a bulk import to start hundreds of plans.** Switch stewardship off before a
  bulk load, on the **Automation** page in BarnCRM Settings, and the records load quietly.
  There are two switches, one for gifts and one for commitments, so stopping a year of
  gifts does not stop the pledges your team enters by hand. Switching either back on does
  not catch up what it missed: a welcome for a gift from three weeks ago is not a welcome.
- **Expecting a paused pledge to start the plan again when it resumes.** Turning a
  commitment back on is a start, but the plan it started the first time is probably still
  running, and the same plan does not run twice on one donor. Mark the first one complete
  or cancelled if you want the sequence laid out again.

## What This Does Not Do Yet

- **BarnCRM does not close a plan for you.** When the last task on a plan closes, the
  plan stays Running until somebody marks it Complete. Closing it automatically would need
  BarnCRM to put automation on the Task object, which it does not ship. Use the
  **Running Plans** list view to see what is still open.

# Ask Cadence Reminders

## What It Does

Fundraisers keep a date in their head for when to ask a donor again. Ask cadence puts that date on the donor record, and reminds the donor's owner when it arrives.

Each person (Contact) and each household or organization (Account) gets three fields:

- **Next Ask Date**: the day the donor should next be asked. Staff enter it, or the donor's open asks set it (see [Asks set the Next Ask Date](#asks-set-the-next-ask-date)).
- **Last Touch Date**: the day somebody last contacted the donor. Staff enter it. BarnCRM does not guess it from tasks or emails.
- **Ask Reminder For Date**: the Next Ask Date a reminder was last made for. The nightly job sets it, and nobody edits it. It is how BarnCRM knows not to remind about the same date twice.

Every night at 3:30 AM, BarnCRM finds donors whose Next Ask Date is today or earlier and creates one ordinary Salesforce task for the donor's owner, due on the Next Ask Date. The task lists the donor on **Name** (people) and **Related To**, so it shows up in the owner's usual task list.

## How to Set It Up

Everything is in the app. You never open Setup.

1. Open **BarnCRM Settings**, choose the **Fundraising** section, and find **Ask Reminders** under **Thank-Yous and Stewardship**. It is **on** by default and does nothing until somebody enters a Next Ask Date. Turn it off if you do not want tasks created. The dates and the list below keep working when it is off.
2. Make sure the nightly run is scheduled (see [Nightly Jobs](nightly-jobs.md)). **Ask Reminders** is one of its rows (on unless turned off), with a one sentence summary of how many reminders it created and how many it could not.
3. Add **Next Ask Date** and **Last Touch Date** to the record pages your fundraisers use. They are on the Contact and Account objects, and the Fundraising permission sets already grant them: **Fundraising Staff Access** and **Fundraising Admin** can edit the two dates, **Fundraising Read Only** can read them. Nobody edits **Ask Reminder For Date**.

## A Five-Minute Walkthrough

Do this as David, with the sample data loaded and **Ask Reminders** on.

1. Open the **Contacts** tab and pick a person from the sample data who has no open ask (an open ask sets the date for you, see [Asks set the Next Ask Date](#asks-set-the-next-ask-date)).
2. Open the person, set **Next Ask Date** to yesterday and **Last Touch Date** to a date last month, and save.
3. Go back to the **Contacts** tab and choose the list view **Who Is Due for an Ask**. The person is in it, with the Last Touch Date, donor level, last gift date, total giving and owner.
4. Open **Nightly Jobs** and select **Run Now** on the **Ask Reminders** row. Its summary says `Created 1 ask reminders.` or more, if other donors were due.
5. Open the owner's task list. A task is there, due on the Next Ask Date, with the person on **Name** and **Related To**. Its description says `This donor's Next Ask Date has arrived.`
6. Select **Run Now** again. The summary says `Created 0 ask reminders.` for this donor: a donor gets one reminder per date.
7. Change the Next Ask Date on the person to another date in the past 30 days and run it once more. That is a new ask, so it gets a new task.

## Who Is Due

Open the **Contacts** or **Accounts** tab and choose the list view **Who Is Due for an Ask**. It shows every donor whose Next Ask Date is today or earlier, with their Last Touch Date, donor level, last gift date, total giving and owner. Click the **Next Ask Date** column heading to sort the longest overdue to the top. The list does not depend on the setting.

## What You Should Know

- **One reminder per donor per date.** Running the job twice, or on every night after the date, creates nothing more. If staff change the Next Ask Date to a different date, that is a new ask and gets a new reminder.
- **A deleted task stays deleted.** BarnCRM remembers the reminder on the donor, not in the task list, so deleting or completing the task does not bring it back. BarnCRM never edits, closes or deletes a task it created.
- **Old dates do not flood anyone.** A Next Ask Date more than 30 days in the past gets no task. This protects the first night you turn the job on, when an old import may have left many stale dates. A date inside the last 30 days that the job missed (for example, jobs were stopped for a week) is caught up. Donors with older dates still show in **Who Is Due for an Ask**.
- **The owner gets the task.** If a donor's owner is an inactive user, no task can be made. The job counts the donor in its summary, writes the reason to the **Error Log**, and tries again the next night. Reassign the donor to an active owner to fix it.
- **One run at a time.** **Run Now** and the nightly schedule start nothing while an ask reminder run is already going. Turning **Ask Reminders** off also stops a run already queued.
- **No emails.** Reminders are tasks inside Salesforce. Nothing is sent to the donor or to the owner by email.

## Asks Set the Next Ask Date

When the [Ask Pipeline](ask-pipeline.md) is in use, a donor's open asks keep their Next Ask Date for you, so the same nightly reminder and the **Who Is Due for an Ask** list cover the pipeline. There is no second job.

- **The earliest open ask wins.** Whenever an ask is created, deleted, restored from the Recycle Bin (it counts again, as when created), or its **Target Date**, **Outcome** or donor changes, the donor's Next Ask Date becomes the earliest **Target Date** among their open asks. Open asks with no Target Date are ignored. While such an ask is open, this overwrites a date entered by hand.
- **When the last open ask closes,** the donor's Next Ask Date takes the closed ask's own **Next Ask Date** (when to ask again), if that date is after today. With no such date, or when the last ask is deleted, the donor's date is cleared.
- **A date entered by hand is kept.** Both rules above change the donor's Next Ask Date only when it is blank or still holds the date the asks had set. If somebody changed it by hand (to a later follow-up, say), the date is kept.
- **Turning it off.** The automation is **Ask: donor Next Ask Date** in the automation console. It is on by default. Off, asks and donor dates are independent again.

## Common Mistakes

**No task appeared for a donor who is due.** Check these in turn: **Ask Reminders** is on in **BarnCRM Settings**; the nightly run is scheduled on **Nightly Jobs**; the Next Ask Date is not more than 30 days in the past (older dates never get a task, though the donor still shows in **Who Is Due for an Ask**); and a reminder was not already made for that date. Change the date to a recent one and run **Ask Reminders** again.

**The task was deleted and did not come back.** BarnCRM remembers the reminder on the donor, not in the task list. Set the Next Ask Date to a different date to get a new reminder.

**`Created 1 ask reminders. 1 could not be created and are in the Error Log.`** (the counts will differ) The donor's owner is an inactive user, so no task can be made. Reassign the donor to an active owner; the job tries again the next night.

**A Next Ask Date entered by hand changed on its own.** The donor has an open ask, and while one is open the earliest Target Date among their open asks overwrites the date. Put the follow-up date on the ask, or close the ask.

## What This Does Not Do Yet

- It does not set the Last Touch Date for you when a task is completed or a gift arrives.
- It does not send a daily digest or a Chatter post.

## Related

- [Stewardship plans](stewardship-plans.md): sequences of follow-up tasks that start when a gift arrives.
- [Donor levels](donor-levels.md): the level shown in the **Who Is Due for an Ask** list.
- User Guide: [Ask reminders](../user-guide/ask-reminders.md). Testing Guide: [Fundraising: ask cadence](../testing-guide/giving-ask-cadence.md).

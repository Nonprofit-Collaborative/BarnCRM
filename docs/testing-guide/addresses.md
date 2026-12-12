# Addresses

Scripts for address records, the primary address, the When one person's address changes setting, the two household moves, the seasonal address swap, and address history (status, dates, former addresses). Setup detail: [Addresses](../admin-guide/addresses.md).

A script that changes a household's billing address, or adds a new primary at a different place, records a move: the old address goes into **Former Addresses**, a closed group at the foot of the card (T-ADDR-16). Open that group first when a step or a cleanup says **Set as Primary** on it.

Before you start: an org from [Before you test](before-you-test.md), with Core deployed and sample data loaded unless a script says otherwise. In a [Core-only real-org sandbox](before-you-test.md#core-only-real-org-sandbox) there is no sample data: create the Zztest fixture first and read Garcia as Zztest. The **Addresses** feature must be on (BarnCRM Settings, **General**). The Garcia Family's sample address is 6830 Sunset Ln, Springfield, IL 62756.

## T-ADDR-01: Addresses Card and Adding a Seasonal Address

**Purpose:** the card shows the primary address and adds a new one.
**Prerequisites:** staff user.
**Smoke:** yes

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **The Garcia Family**. | The **Addresses** card shows one **Home** address, 6830 Sunset Ln, Springfield IL 62756, with a **Primary** badge and no **Set as Primary** button. |
| 2 | Select **Add Address** on the card. | A **New Address** form opens with a **Primary** tick box (unticked), Type, Street, City, State, Postal Code, Country and the four seasonal boxes. |
| 3 | Enter Type **Seasonal**, Street `4120 East Camelback Road`, City `Phoenix`, State `AZ`, Postal Code `85018`, Country `United States`, Seasonal Start Month `1`, Start Day `1`, End Month `3`, End Day `31`. Select **Add Address** in the form. | Toast **Address saved.** A second card reads **Used from January 1 to March 31**, with a **Set as Primary** button and no badge. |
| 4 | Open the **Addresses** tab. | Both Garcia addresses are listed. |

**Cleanup:** keep the Phoenix address for T-ADDR-02 to T-ADDR-07.

## T-ADDR-02: Set as Primary, and Back

**Purpose:** Set as Primary copies the address to the household and its members, and can be moved back.
**Prerequisites:** staff user, T-ADDR-01 done, **When one person's address changes** set to **Everyone in the household moves together** (ships that way).

| Step | Action | Expected result |
|---|---|---|
| 1 | Select **Set as Primary** on the Phoenix card. | Toast **This is now the primary address, and it has been copied to the standard address fields.** The **Primary** badge moves to Phoenix. |
| 2 | Look at the household's **Details**. | Billing Address reads Phoenix, AZ 85018, without a reload. |
| 3 | Open Harper Garcia. | Her mailing address is Phoenix. |
| 4 | Undo: back on the household, select **Set as Primary** on the Home card. | The badge returns to Home; Billing Address reads Springfield again. Both addresses are still on the card. |

**Cleanup:** None.

## T-ADDR-03: Bad Input Is Refused

**Purpose:** address validation messages appear and nothing is saved.
**Prerequisites:** admin, The Garcia Family.

| Step | Action | Expected result |
|---|---|---|
| 1 | **Add Address** with Type **Seasonal** and Street `1 Test St`, no seasonal dates. Submit with **Add Address** in the form. | Refused: **A seasonal address needs a start month, a start day, an end month, and an end day so we know when to use it.** |
| 2 | Set Start Month `4`, Start Day `31`, End Month `5`, End Day `1`. Submit again. | Refused: **A seasonal day is a day its month has: 1 to 31, or 1 to 30 in April, June, September and November, or 1 to 29 in February.** |
| 3 | Set Start Month `13`, Start Day `1`. Submit again. | Refused: **A seasonal month is a number from 1 (January) to 12 (December).** |
| 4 | Set Start Month `11`, Start Day `1`, End Month `3`, End Day `31`. Submit again. | Saved, shown as **Used from November 1 to March 31** (one range across New Year). |
| 5 | Open the primary Home address from the **Addresses** tab, untick **Primary**, and save. | Refused: **This is the address in use. To change that, make another address the primary, or delete this one.** |
| 6 | On the **Addresses** tab select **New**, fill **Household or Organization** with The Garcia Family and **Person** with Harper Garcia, add a street, and save. | Refused: **An address belongs to one household, one organization, or one person. Choose only one.** |

**Cleanup:** delete the November to March address.

## T-ADDR-04: A Person's Address Edit Moves the Household

**Purpose:** with the default setting, editing a member's mailing address moves everyone and keeps history.
**Prerequisites:** admin, setting **Everyone in the household moves together**. Mailing Address is in the person page's **Reaching This Person** section.

| Step | Action | Expected result |
|---|---|---|
| 1 | On Harper Garcia, change Mailing Street to `12 New Test Rd` and save. | Saved. |
| 2 | Open The Garcia Family. | A new **Home** card, 12 New Test Rd, carries **Primary**. The old Sunset Ln card is still there without the badge. Billing Address shows the new street. |
| 3 | Open Luis Garcia. | His mailing street is **12 New Test Rd**. |
| 4 | Undo: on the household, **Set as Primary** on the Sunset Ln card. | Household and members are back on Sunset Ln. |

**Cleanup:** delete the 12 New Test Rd address.

## T-ADDR-05: A Person's Address Edit Gives a Personal Address

**Purpose:** with **Only that person moves**, the edit stays with one person.
**Prerequisites:** admin.

| Step | Action | Expected result |
|---|---|---|
| 1 | In **BarnCRM Settings**, **Addresses**, set **When one person's address changes** to **Only that person moves** and save. | Saved. |
| 2 | On Diego Garcia, change Mailing Street to `9 Dorm Test Hall` and save. | Saved. |
| 3 | Look at Diego's **Addresses** card. | A card for 9 Dorm Test Hall with **Primary**. |
| 4 | Open The Garcia Family and Luis. | Both still show Sunset Ln. |
| 5 | Set the setting back to **Everyone in the household moves together** and save. | Saved. |

**Cleanup:** delete Diego's personal address and set his Mailing Street back to 6830 Sunset Ln.

## T-ADDR-06: Turn on Seasonal Addresses and Run the Seasonal Swap

**Purpose:** turning on Seasonal Addresses schedules the nightly swap with no other step, and the swap runs and swaps a seasonal address in.
**Prerequisites:** admin, T-ADDR-01 done, **Turn on seasonal addresses** not ticked and the swap not scheduled.
**Smoke:** yes

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **Addresses**. | **Turn on seasonal addresses** is not ticked. The **Seasonal Address Swap** section reads **Seasonal Addresses is off, so seasonal addresses will not move on their own. Turn it on above and choose Save to schedule the nightly swap.** It has **Run the Swap Now** and no **Schedule Nightly Run** or **Stop Nightly Run** button. |
| 2 | Tick **Turn on seasonal addresses** and choose **Save**. Do not refresh the page. | **Your settings are saved.** The section now reads **The swap runs every night at 12:30 AM, in your organization's time zone.** with the next run date below. |
| 2a | Untick **Turn on seasonal addresses** and choose **Save**, then tick it and **Save** again. | After the untick the section reads **Seasonal Addresses is off...** with no next run date. After the second save it reads **The swap runs every night...** again, and **Org Checkup** does not list the swap as unscheduled. |
| 3 | Edit the Phoenix address so its season runs from yesterday to a date next month. | Saved. |
| 4 | Select **Run the Swap Now**. | **The swap has started. Refresh this page in a minute to see what it did.** |
| 5 | Wait a minute and refresh. | **Seasonal Addresses Last Swapped** shows a time a minute ago and **1 moved to a seasonal address, 0 moved back, 0 could not be changed.** |
| 6 | Open The Garcia Family. | **Primary** is on Phoenix; Billing Address reads Phoenix; the Home address record has **Replaced By Seasonal** ticked. |
| 7 | Open **Home**. | **Needs Attention** has no seasonal address row (the swap has run and is scheduled). |

**Cleanup:** keep **Turn on seasonal addresses** on for T-ADDR-07.

## T-ADDR-07: The Season Ends and the Address Moves Back

**Purpose:** the swap puts the replaced address back when a season ends.
**Prerequisites:** admin, T-ADDR-06 done.

| Step | Action | Expected result |
|---|---|---|
| 1 | Set the Phoenix address's end month and day to yesterday and save. | Saved. |
| 2 | **BarnCRM Settings**, **Addresses**, **Run the Swap Now**, wait a minute, refresh. | **0 moved to a seasonal address, 1 moved back, 0 could not be changed.** |
| 3 | Open The Garcia Family. | **Primary** is back on the Home address; Billing Address reads Springfield. |
| 4 | Untick **Turn on seasonal addresses** and choose **Save**. | The **Seasonal Address Swap** section reads **Seasonal Addresses is off, so seasonal addresses will not move on their own. Turn it on above and choose Save to schedule the nightly swap.** |

**Cleanup:** delete the Phoenix address.

## T-ADDR-08: Overlapping Seasons and Deleting the Primary

**Purpose:** overlapping seasons are reported, and a deleted primary is replaced by a non-seasonal address.
**Prerequisites:** admin, a test household: create contact `Ada` `Testaddr` with no account (a household is created).

| Step | Action | Expected result |
|---|---|---|
| 1 | On the household, add a **Home** address `1 Year Round Test St`. | It is the first address, so it gets **Primary** at once. |
| 2 | Add a **Work** address `2 Work Test St`, then two **Seasonal** addresses whose seasons both cover today. | Both save. |
| 3 | **Run the Swap Now** and refresh after a minute. | The summary counts one move. The **Error Log** has a warning: **Two seasonal addresses cover today, so BarnCRM used the first added. Change one's dates.** The first seasonal address is the primary. |
| 4 | Delete both seasonal addresses. | **Primary** goes to a non-seasonal address (the most recently created: 2 Work Test St), never a seasonal one. |

**Cleanup:** delete Ada Testaddr, the household and its addresses.

## T-ADDR-09: Read-Only User

**Purpose:** a read-only user sees addresses and the swap status but changes nothing.
**Prerequisites:** read-only user.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open The Garcia Family. | The **Addresses** card lists the addresses. |
| 2 | Look at a non-primary address. | It shows no **Set as Primary** button. The **Primary** badge still shows on the primary one. |
| 3 | Look at the card header. | There is no **Add Address** button. |
| 4 | Open **BarnCRM Settings**, **Addresses**. | The last run shows; **Turn on seasonal addresses** and **Run the Swap Now** are disabled, with **You can see when the swap last ran. Running it needs the Manage BarnCRM Settings permission.** |

**Cleanup:** None.

## T-ADDR-10: State and Country Codes with State and Country Picklists On

**Purpose:** an address typed with codes reaches the standard address fields in an org with State and Country Picklists.
**Prerequisites:** staff user, in an org where Setup, **State and Country/Territory Picklists** are turned on. The Garcia Family with Harper Garcia as a member.

| Step | Action | Expected result |
|---|---|---|
| 1 | On The Garcia Family, select **Add Address**. Enter Type **Home**, Street `55 Lake Street`, City `Chicago`, State `IL`, Postal Code `60601`, Country `US`. Select **Add Address** in the form, then **Set as Primary** on the new card. | Toast **This is now the primary address, and it has been copied to the standard address fields.** |
| 2 | Look at the household's **Details**. | Billing Address reads Chicago, Illinois 60601, United States. |
| 3 | Open Harper Garcia. | Her mailing address reads Chicago, Illinois, United States. |

**Cleanup:** set the previous address as the primary again and delete the Chicago address.

## T-ADDR-11: Editing a Household's Billing Address Moves the Household

**Purpose:** a billing address typed on the household after it was created becomes its primary address and reaches its members.
**Prerequisites:** staff user, The Garcia Family on its Sunset Ln Home address.

| Step | Action | Expected result |
|---|---|---|
| 1 | On The Garcia Family, **Details**, change Billing Street to `27 Billing Test Ave` and save. | Saved. |
| 2 | Look at the **Addresses** card. | A new **Home** card, 27 Billing Test Ave, carries **Primary**. The Sunset Ln card is still on file, under **Former Addresses**, ended today. |
| 3 | Open Luis Garcia. | His mailing street is **27 Billing Test Ave**. |
| 4 | Back on the household, save the record again without changing the address. | No third card is added. |
| 5 | Undo: **Set as Primary** on the Sunset Ln card. | Billing Address and members are back on Sunset Ln. |

**Cleanup:** delete the 27 Billing Test Ave address.

## T-ADDR-12: A Person with an Address of Their Own Stays Put When the Household Moves

**Purpose:** a household's address change, by any route, leaves a member who has their own primary address where they are, and still moves everyone else.
**Prerequisites:** admin, T-ADDR-01 done (the Phoenix seasonal address exists).

| Step | Action | Expected result |
|---|---|---|
| 1 | On Diego Garcia, select **Add Address** on his **Addresses** card: Type **Home**, Street `9 Dorm Test Hall`, City `Urbana`. Select **Add Address** in the form. | It is his first address, so it carries **Primary**. His mailing street reads 9 Dorm Test Hall. |
| 2 | On The Garcia Family, **Set as Primary** on the Phoenix card. | Harper and Luis read Phoenix. Diego still reads **9 Dorm Test Hall**. |
| 3 | **Set as Primary** on the Sunset Ln card. | Harper and Luis read Sunset Ln. Diego still reads 9 Dorm Test Hall. |
| 4 | On the household's **Details**, change Billing Street to `27 Billing Test Ave` and save. | Harper and Luis read 27 Billing Test Ave. Diego still reads 9 Dorm Test Hall. |
| 5 | Delete Diego's 9 Dorm Test Hall address, then on the household **Set as Primary** on the Sunset Ln card. | Everyone, Diego included, reads Sunset Ln. |
| 6 | Flexible way of belonging only (junction mode): add Luis to a second household as a member who is not primary there, and on that household **Set as Primary** on any other address. | Luis still reads Sunset Ln: that household is not his household. |

**Cleanup:** delete the 27 Billing Test Ave address, and Luis's second membership if you added one.

## T-ADDR-13: Nobody Moves Until You Choose

**Purpose:** with **When one person's address changes** set to **That person now, others when you choose**, a person's edit stays theirs, a household change moves the household only, and the seasonal swap still moves everyone without an address of their own.
**Prerequisites:** admin, T-ADDR-01 done (the Phoenix seasonal address exists), the Garcia household on Sunset Ln and no member with an address of their own.

| Step | Action | Expected result |
|---|---|---|
| 1 | In **BarnCRM Settings**, **Addresses**, look at **When one person's address changes**. | It shows **Everyone in the household moves together**, never an empty box. |
| 2 | Set **When one person's address changes** to **That person now, others when you choose** and save. | Saved. |
| 3 | On Harper Garcia, change Mailing Street to `14 Manual Test Ct` and save. | Harper's **Addresses** card has a 14 Manual Test Ct card with **Primary**. The Garcia Family's primary is still Sunset Ln, and Luis still reads Sunset Ln. |
| 4 | On The Garcia Family's **Details**, change Billing Street to `27 Manual Billing Ave` and save. | A new **Home** card, 27 Manual Billing Ave, carries **Primary**, and Billing Address shows it. Luis still reads **Sunset Ln**. |
| 5 | Set the Phoenix address's dates so today falls inside them (as in T-ADDR-06 step 3), then in **BarnCRM Settings**, **Addresses**, choose **Run the Swap Now** and refresh after a minute. | **Primary** is on Phoenix, and Luis reads Phoenix: the swap still moves him. Harper still reads 14 Manual Test Ct. |

**Cleanup:** set **When one person's address changes** back to **Everyone in the household moves together** and save. Put the Phoenix dates back to January 1 to March 31 and run the swap again. On the household, **Set as Primary** on the Sunset Ln card, then delete the 27 Manual Billing Ave address. Delete Harper's 14 Manual Test Ct address and set her Mailing Street back to 6830 Sunset Ln.

## T-ADDR-14: Move the Household Here

**Purpose:** **Move the Household Here** on a person's own address makes it the household's primary address, moves everyone without an address of their own, and returns the person to the household's address from then on. With several households, the card asks which.
**Prerequisites:** staff user, the Garcia household on Sunset Ln, **When one person's address changes** set to **Everyone in the household moves together**, no member with an address of their own.

| Step | Action | Expected result |
|---|---|---|
| 1 | On Diego Garcia, select **Add Address** on his **Addresses** card: Type **Home**, Street `9 Dorm Test Hall`, City `Urbana`. Select **Add Address** in the form. | His card carries **Primary** (with a star); its **More** menu offers **Edit**, the status choices and **Move the Household Here**, and **Set as Primary** is not a menu item. A seasonal address of his own would not offer the move. |
| 2 | From the address's **More** menu select **Move the Household Here**. | A confirmation opens: **Make This the Household's Primary Address?**, with **Cancel** and **Move the Household Here**. With one household there is no **Which household?** choice. |
| 3 | Select **Cancel**. | The confirmation closes; nothing changed. |
| 4 | Select **Move the Household Here** again, then **Move the Household Here** in the confirmation. | Toast **The household now uses this address.** |
| 5 | Open The Garcia Family. | A new **Home** card, 9 Dorm Test Hall, carries **Primary**; Sunset Ln is still on the card. Billing Address reads 9 Dorm Test Hall. Harper and Luis read 9 Dorm Test Hall. |
| 6 | Open Diego Garcia. | His own 9 Dorm Test Hall card is still there, without **Primary**. On the household, **Set as Primary** on the Sunset Ln card: Diego moves back to Sunset Ln with everyone. |
| 7 | Flexible way of belonging only (junction mode): add Diego as a member (not primary) of another household, add him an address of his own again, and select **Move the Household Here**. | The confirmation shows **Which household?** with The Garcia Family first. Pick the other household and confirm: that household moves to his address, and Diego keeps his own address. |

**Cleanup:** on The Garcia Family, **Set as Primary** on Sunset Ln if it is not already, then delete the 9 Dorm Test Hall addresses (household and Diego's). Remove Diego's second membership and that household's new address if you made them.

## T-ADDR-15: Give This Address to Members

**Purpose:** **Give This Address to Members** on a household's primary address lists who will move and who has an address of their own, and moves only the people ticked among the latter.
**Prerequisites:** staff user, the Garcia household on Sunset Ln, **When one person's address changes** set to **That person now, others when you choose**.

| Step | Action | Expected result |
|---|---|---|
| 1 | On Diego Garcia, add a **Home** address `9 Dorm Test Hall`, City `Urbana`. On Harper Garcia, add a **Home** address `14 Manual Test Ct`. | Each carries **Primary** on their own card. |
| 2 | On The Garcia Family's **Details**, change Billing Street to `27 Manual Billing Ave` and save. | The new card carries **Primary**. Luis still reads Sunset Ln: nobody moved. |
| 3 | On the household's 27 Manual Billing Ave line, open the **More** menu. | It offers **Give This Address to Members**. The other household addresses' menus do not. |
| 4 | Select **Give This Address to Members**. | The confirmation lists **These people will get this address:** Luis Garcia, and under **These people have an address of their own and stay where they are unless you tick them:** a tick box for Diego Garcia and one for Harper Garcia, both unticked. |
| 5 | Tick Harper only, then select **Give This Address to Members** in the confirmation. | Toast **Everyone's address has been updated.** |
| 6 | Open Luis, Harper and Diego. | Luis and Harper read 27 Manual Billing Ave; Harper's own card is still on file, under **Former Addresses**, ended today. Diego still reads 9 Dorm Test Hall. |
| 7 | On the household, select **Give This Address to Members** again. | Luis and Harper are listed as getting the address, and only Diego has a tick box. Select **Cancel**: nothing changes. |
| 8 | As a read-only user, open The Garcia Family and Diego Garcia. | Neither **Give This Address to Members** nor **Move the Household Here** shows. |

**Cleanup:** set **When one person's address changes** back to **Everyone in the household moves together** and save. On the household, **Set as Primary** on the Sunset Ln card and delete the 27 Manual Billing Ave address. Delete Diego's 9 Dorm Test Hall and Harper's 14 Manual Test Ct addresses, then **Set as Primary** on Sunset Ln once more so everyone reads it.

## T-ADDR-16: A Move Ends the Old Address

**Purpose:** a new primary address added on the card ends the one it replaces, the card keeps former addresses in a closed group with their dates, and **Set as Primary** is not a move.
**Prerequisites:** staff user, the Garcia household on Sunset Ln with no other Home address.
**Smoke:** yes

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **The Garcia Family** and select **Add Address**. | The form has a **Primary** tick box. |
| 2 | Enter Type **Home**, Street `55 Move Test Rd`, City `Tucson`, tick **Primary**, and select **Add Address** in the form. | 55 Move Test Rd is at the top with **Primary** and **Since** today's date. Billing Address reads 55 Move Test Rd. |
| 3 | Look below the addresses in use. | A closed group **Former Addresses (1)**. The Sunset Ln card is not shown. |
| 4 | Select **Former Addresses (1)**. | The group opens and shows the Sunset Ln card, reading **Until** today's date (it has no start date: it was added without one). Select the heading again: the group closes. |
| 5 | Open the Sunset Ln address record (Addresses related list). | **Status** is **Former** and **End Date** is today, in the **History** section. |
| 6 | Back on the household, open **Former Addresses** and select **Set as Primary** on Sunset Ln. | Sunset Ln is back with the addresses in use, with **Primary** and no end date. 55 Move Test Rd is still in use (no **Former Addresses** group): **Set as Primary** ends nothing. |
| 7 | On Diego Garcia, add a **Home** address `9 Dorm Test Hall` (his first, so it is his primary), then select **Move the Household Here** and confirm. | On The Garcia Family, 9 Dorm Test Hall is the primary and the previous primary is under **Former Addresses**. Diego's own 9 Dorm Test Hall card is still in use: the household moved to the place he already lives. |

**Cleanup:** on the household, open **Former Addresses**, **Set as Primary** on Sunset Ln, then delete the 55 Move Test Rd and 9 Dorm Test Hall addresses (the household's and Diego's).

## T-ADDR-17: Undeliverable and the Status Menu

**Purpose:** staff mark an address Former, Undeliverable or Current from the card; an undeliverable primary is flagged and counted by the Data Quality check, which opens in Record Finder.
**Prerequisites:** staff user and an admin, T-ADDR-01 done (the Phoenix seasonal address exists), the Garcia household on Sunset Ln.

| Step | Action | Expected result |
|---|---|---|
| 1 | On The Garcia Family, open the **More** menu (the arrow) on the Sunset Ln line. | **Edit** and **Mark as Undeliverable** only (plus **Give This Address to Members**): the primary cannot be marked Former. |
| 2 | Choose **Mark as Undeliverable**. | Toast **The address status is saved.** The line has a red **Undeliverable** badge and a warning notice: **Mail sent to this primary address comes back. Add the new address with Primary ticked, or choose Set as Primary on another address.** |
| 3 | As the admin, open **Org Optimizer**, **Data Quality**. | **Primary Addresses Marked Undeliverable** shows **1** or more. |
| 4 | Select **Open in Record Finder** on that check. | Record Finder opens the saved query **Data Quality: Primary Addresses Marked Undeliverable**, already run, and the Garcia Sunset Ln address is listed. |
| 5 | Back on the household, open the **More** menu on the Phoenix line and choose **Mark as Former**. | Phoenix moves into **Former Addresses** on a shaded line, reading **Until** today's date. |
| 6 | Open **Former Addresses** and choose **Mark as Current** on Phoenix. | Phoenix is back with the addresses in use, with no dates shown. |
| 7 | On Sunset Ln choose **Mark as Current**. | The badge and the warning go. |
| 8 | As a read-only user, open The Garcia Family. | No **More** menu and no **Set as Primary** on any line. |
| 9 | As a user whose profile and permission sets give no read on the address **Status**, **Start Date** and **End Date** fields, open The Garcia Family. | The Addresses card still loads, every address shows with the addresses in use (none under **Former Addresses**), and no dates are shown. |
| 10 | As staff, open **More** on the Sunset Ln line and choose **Edit**; then select the type at the top of the line. | **Edit** opens the standard edit form for Sunset Ln (close it with **Cancel**). The type opens the address record. |

**Cleanup:** none (Sunset Ln and Phoenix are both Current again).

## T-ADDR-18: The Seasonal Swap Is Not a Move

**Purpose:** the seasonal swap moves the primary without ending or starting anything, and a Former seasonal address is not swapped in.
**Prerequisites:** admin, T-ADDR-01 done, **Turn on seasonal addresses** on.

| Step | Action | Expected result |
|---|---|---|
| 1 | Set the Phoenix address's dates so today falls inside them (as in T-ADDR-06 step 3) and choose **Run the Swap Now** in **BarnCRM Settings**, **Addresses**. Refresh after a minute. | **Primary** is on Phoenix. Sunset Ln is still with the addresses in use, not under **Former Addresses**, and neither card shows a date. |
| 2 | Put the Phoenix dates back to January 1 to March 31 and run the swap again. | **Primary** is back on Sunset Ln. Still no **Former Addresses** group. |
| 3 | Set the Phoenix dates so today falls inside them again, then mark Phoenix **Former** from its status menu, and run the swap. | **Primary** stays on Sunset Ln: a Former seasonal address is not swapped in. |

**Cleanup:** mark Phoenix **Current** again and put its dates back to January 1 to March 31.

## T-ADDR-19: Extra Fields on the Addresses Card

**Purpose:** the admin's Extra fields on the Addresses card choice adds fields to every address on the card, and nothing is added until something is ticked.
**Prerequisites:** admin, T-ADDR-01 done.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **Addresses**. | In the **Address Card** box, **Extra fields on the Addresses card** is a list of tick boxes (the address fields, including **Address Number** and **Verification Status**), none ticked, with no "Default, not yet saved." note and no **Keep This Setting** button. |
| 2 | Open The Garcia Family. | The cards show only type, street, city, country, dates and badges. |
| 3 | In **Extra fields on the Addresses card** tick **Verification Status** and **Address Number** and choose **Save**. | **Your settings are saved.** |
| 4 | Open The Garcia Family again (refresh the page). | Every address card shows **Verification Status** and **Address Number** with their values. |
| 5 | Untick both and save. | The extra fields are gone after a refresh. |

**Cleanup:** none.

## T-ADDR-20: A Chosen Move Leaves Out the Deceased and Tells Same Names Apart

**Purpose:** confirm Give This Address to Members neither moves nor lists a deceased member, and
shows a birthdate or email beside people who share a name.
**Prerequisites:** admin; the sample data loaded; **When one person's address changes** set to **That person now, others when you choose**.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open a sample household with a deceased member (five have one). Give a living member an address of their own. | Saved. |
| 2 | On the household's primary address card, select **Give This Address to Members**. | The deceased member is in neither list. The living member with their own address has a tick box. |
| 3 | Select **Cancel**. Add a contact to the household with the same first and last name as a member who has their own address, a different birthdate, and an address of their own. Select **Give This Address to Members** again. | The two people who share a name each show their birthdate in brackets after the name. A person with no birthdate shows their email instead. |
| 4 | Tick nobody and select **Give This Address to Members**. | The living members without an address of their own read the household's address. The deceased member's address has not changed. |

**Cleanup:** delete the contact added in step 3 and the address added in step 1, and set **When one person's address changes** back to **Everyone in the household moves together**.

## T-ADDR-21: Addresses Go and Come Back With Their Record

**Purpose:** confirm a deleted organization's or person's addresses go to the Recycle Bin with it and come back with it, the Keep choice leaves them, and a merge keeps them.
**Prerequisites:** admin; **When a record with addresses is deleted** shows **Delete them too (restored with the record)** on **BarnCRM Settings**, **Addresses**.

| Step | Action | Expected result |
|---|---|---|
| 1 | Create an organization `Zztest Delete Org` and give it an address `1 Test Way` on its **Addresses** card. | Saved; the address is its primary. |
| 2 | Delete `Zztest Delete Org`. Open the **Recycle Bin**. | Both the organization and the address `1 Test Way` are there. |
| 3 | Restore `Zztest Delete Org` only. Open it. | Its **Addresses** card shows `1 Test Way` again as its primary. |
| 4 | Set **When a record with addresses is deleted** to **Keep them, attached to no one** and save. Delete `Zztest Delete Org` again. | The organization is in the Recycle Bin; on the **Addresses** tab `1 Test Way` is still there, with no account, contact or person account. |
| 5 | Set the setting back to **Delete them too (restored with the record)**. Create two people `Zztest Merge` and `Zztest Merge2`, give `Zztest Merge2` an address `2 Test Way`, and merge them keeping `Zztest Merge`. | `Zztest Merge` shows `2 Test Way` on its **Addresses** card; it is not in the Recycle Bin. |

**Cleanup:** delete `Zztest Merge` and the address `1 Test Way`; empty them from the Recycle Bin.

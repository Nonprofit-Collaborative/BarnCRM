# Installing BarnCRM

> **Not for production orgs:** BarnCRM is in Beta. We do not recommend installing Beta versions in a production Salesforce org. Use a sandbox, a free Developer Edition org or a scratch org. The production steps below are for when a release says it is ready for production.

## 1. What It Does

BarnCRM is published as Beta versions of second-generation managed packages, installed from
install links ([Versions](../versions.md)). Contributors can also deploy the repository's source
with the Salesforce command line. This page says which Salesforce orgs it runs in, how much room
each package takes, how to install from a Beta package, how to install from source, and how to
take a newer version.

> **A Beta cannot be upgraded to a later Beta.** To take a newer Beta, uninstall the old one
> (which deletes BarnCRM's records) and install the new one. See [Upgrades](upgrades.md).

### Supported Editions

| Salesforce edition or license | Supported | Why |
|---|---|---|
| Enterprise Edition, including Nonprofit Cloud (Agentforce Nonprofit) and Power of Us orgs | Yes | |
| Unlimited Edition (and the older Performance Edition) | Yes | |
| Developer Edition | Yes | A free org for trying BarnCRM. Its data storage is small, so load the sample data in moderation. |
| Salesforce Platform and Lightning Platform Plus licenses (staff without Sales or Service Cloud) | Yes | Core and every module run in a Platform-only org. |
| Professional Edition | No | BarnCRM does not support Professional Edition. |
| Lightning Platform Starter licenses | No | A Starter user can use only 10 custom objects, and every BarnCRM role needs more. |
| Group, Essentials and Starter editions | No | No Apex code. |

### How Much Room It Takes

BarnCRM installed from source counts toward your org's limits, beside your own work. An
installed managed package's Apex code does not count toward the org's Apex limit. The table
lists every package's Apex code, custom labels and custom objects, so you can check which mix
fits your org.

| Package | Apex code (characters) | Custom labels | Custom objects and settings |
|---|---|---|---|
| Core (with Rollup Builder and Payments) | 2,344,947 | 1,223 | 39 |
| Nonprofit (Fundraising, Volunteers, Programs, Logic Model Builder, Grants and Grantmaking) | 1,333,661 | 722 | 61 |
| Forms and Portals | 137,768 | 29 | 7 |
| Events | 178,760 | 43 | 20 |
| Memberships | 38,664 | 0 | 2 |
| Projects | 113,100 | 0 | 16 |
| Integration Builder | 271,463 | 0 | 3 |
| Admin and Data Management | 363,820 | 179 | 3 |
| **All eight** | **4,782,183** | **2,196** | **151** |
| **Org limit** | 6,000,000 (can be raised) | 5,000 | 200 Enterprise, 2,000 Unlimited, 400 Developer |

A Lightning Platform Plus license allows 110 custom objects per user (per Salesforce's public
pricing page). Add up the objects of the packages you plan to install, from the table, to see
which mix fits the licenses your staff hold.

BarnCRM Nonprofit is one package and installs every area in it together. Apex is counted as the
org counts it (comments and tests left out). Measured 2026-12-21. The install pre-check below
measures the release you are installing, against your org.

**BarnCRM Admin and Data Management** is optional and needs Core only: the Org Optimizer page
and every section on it (Data Quality, Field Usage, Access Explorer and the rest), the
Archive and Backup tab (Backup Sets, Archive Rules, Archived Records), the
Advanced Duplicates tab (similar-name pairing, Auto-Merge, Merge Records), Advanced Reporting,
and the Migration Assistant with the NPSP and Nonprofit Cloud household
tools. Without it there is
no Org Optimizer tab, no Archive and Backup tab, no Advanced Duplicates tab,
no Advanced Reporting and no Migration Assistant; the rest of BarnCRM
works as before (see [Org Optimizer](org-optimizer.md#2-where-it-comes-from)).

**More room for Apex code.** If the pre-check says your Apex code will not fit, install fewer
modules, or ask Salesforce for a higher limit: open a case with Salesforce Support from the
Help menu, asking to increase the Apex code character limit (Salesforce Help article "Increase
Apex Code Character Limit"). Support decides; raises above 10,000,000 characters get a closer
look.

## 2. How to Turn It On

There are two ways: from a Beta package (for administrators trying BarnCRM) and from the
repository's source (for contributors).

### From a Beta Package

Each BarnCRM package is published as a Beta version of a second-generation managed package. Its
install link is on [Versions](../versions.md).

> **A Beta cannot be upgraded to a later Beta.** Salesforce does not allow it. To move to a newer
> Beta, uninstall the package, which deletes BarnCRM's records, and install the newer Beta. Use a
> sandbox, a scratch org or a Developer Edition org, and treat the data in it as disposable.

1. **Turn on the Apex setting first.** In Setup, search for **Apex Settings**, check **Deploy
   Metadata from Non-Certified Package Versions via Apex** and save. BarnCRM saves every setting
   as a small metadata deployment, and Salesforce accepts those from a Beta only after you allow
   them once. If you install first, BarnCRM runs on its defaults and every save on BarnCRM
   Settings says it was refused; turn the setting on, then choose **Finish Setup** on Org
   Checkup's **Setup never ran for** finding.
2. **Install Core first.** Open the Core install link on [Versions](../versions.md). Every other
   package depends on Core, so Core goes in before any of them; the rest can follow in any order
   (BarnCRM Nonprofit, Forms and Portals, Events, Memberships, Projects, Integration Builder,
   Admin and Data Management). Install only the ones you will use.
3. **Choose Install for Admins Only** on each install (see
   [Installing a BarnCRM Package](#installing-a-barncrm-package)).
4. **Finish setup.** Open the BarnCRM app and follow [Getting Started](getting-started.md); its
   first step, **Turn On BarnCRM**, also schedules BarnCRM's nightly run. If anything did not
   finish, **Org Checkup** names it and **Finish Setup** runs it
   ([Org Checkup](health-check.md)).

The footprint table above lists what each package adds, so you can check that the mix you want
fits your org before you install.

### Installing a BarnCRM Package

When you install any BarnCRM package (Core or a module) from its install link, Salesforce asks
who to install it for. **Choose Install for Admins Only.** **Install for All Users** gives every
profile, Standard User included, every BarnCRM custom permission the package ships, such as
Manage BarnCRM Settings, Erase People and Bulk Delete Records, which would make every user a
BarnCRM administrator. BarnCRM gives people access through its roles and permission sets, on
the **Access** page of BarnCRM Settings, never through profiles.

As a safety net, **Finish Setup** takes BarnCRM's custom permissions off every profile except
System Administrator (an install cannot, because it runs as the install user). Org Checkup
reports any profile that holds one later, such as after a module installed for all users
(**BarnCRM Permissions on Profiles**, with a **Remove From Profiles** fix; see
[Org Checkup](health-check.md)). So if you have put a BarnCRM permission on another profile
yourself, Finish Setup or that fix removes it: give it through a BarnCRM role or a permission set
instead.

### From Source (for Contributors)

Contributors can instead deploy the repository's source to a scratch org or sandbox. This is done
from a computer's command line. A source install counts toward your org's limits as described
above, and cannot be upgraded in place to a package install. You need:

1. The Salesforce CLI (`sf`, version 2) and Python 3.9 or later.
2. The BarnCRM repository at the release you are installing (`git clone`, then `git checkout`
   the release tag named in its release notes).
3. Your org connected to the CLI: `sf org login web --alias myorg` (for a sandbox add
   `--instance-url https://test.salesforce.com`), as a System Administrator.

### Step 1: Run the Pre-Check

```
python3 scripts/org/install-precheck.py myorg --modules core,nonprofit
```

Name the packages you plan to install; the ones they need are added (BarnCRM Nonprofit adds
Core). Leave `--modules` out to check every module. It only reads from your org,
changes nothing and prints nothing about your login. Each line is PASS, WARN or FAIL:

- **Edition:** your edition is supported, and no users are on Platform Starter.
- **Apex, Labels, Objects:** your own Apex code, custom labels and custom objects plus
  BarnCRM's fit your org's limits. WARN means it fits with little room to spare.
- **Names:** no object, field on a standard object, list view, class, label, tab, static
  resource, component, page, permission set or flow that BarnCRM ships has the same name as
  one your org already has. A deploy would quietly change a same-named item of yours, or
  fail on it.
- **Test fit:** active validation rules and required fields on Account and Contact, which
  BarnCRM's tests can trip during a production install (see
  [If a Test Fails](#if-a-test-fails)).

Fix every FAIL before installing. If you have support's higher Apex limit, add
`--apex-limit <characters>`.

**Let BarnCRM save its settings (package installs only), before you install.** BarnCRM keeps
every setting as custom metadata, and saves it with a small metadata deployment, starting with
the install itself. When you install BarnCRM from a package version that has not passed
Salesforce's security review, Salesforce accepts those deployments only after you allow them
once: in Setup, search for **Apex Settings**, check **Deploy Metadata from Non-Certified Package
Versions via Apex**, and save. Do it before installing, so the install's own setup can save
its settings. If you install first, BarnCRM runs on its defaults, every save on BarnCRM Settings
says it was refused, and Org Checkup reports **Setup never ran for** Core: turn the setting on,
then choose **Finish Setup** on that finding. The same setting lets Turn On BarnCRM and Org
Checkup add **Log a Call**, **New Task** and **New Event** to BarnCRM's page layouts, which a
package cannot ship. An org built by deploying the source needs no change.

### Step 2: Install

**In a sandbox, a Developer Edition org or a scratch org**, one command deploys the packages in
stages and runs their setup steps:

```
scripts/org/deploy-packages.sh myorg
```

Add `--core-only` for Core alone. Without it the command deploys every BarnCRM package (Core
first, then each module package in dependency order).

Install order: every package installs after Core, in any order. Rollup Builder and Payments
come with Core and are turned on and off in BarnCRM Settings ([Turn On Switches](barncrm-settings.md)).

**In a production org**, validate first, then deploy what was validated. Production runs
Apex tests on every deploy that carries code. By default those are all the tests in your org,
your own included, so one of your own old failing tests would stop BarnCRM's install. Run only
BarnCRM's tests instead (`RunSpecifiedTests`); `list-package-tests.py` lists them for the
packages you name:

```
sf project deploy validate --target-org myorg \
  --source-dir packages/core --source-dir packages/nonprofit \
  --test-level RunSpecifiedTests \
  --tests $(python3 scripts/org/list-package-tests.py core nonprofit) \
  --wait 120
sf project deploy quick --job-id <the Id the validation printed> --target-org myorg --wait 60
```

Name the same packages in both places. With `RunSpecifiedTests`, each BarnCRM class needs 75%
test coverage from those tests, which they give.

A deploy is not an install, so BarnCRM's setup steps have not run yet. Run them:

```
sf org assign permset --name BarnCRM_Admin --target-org myorg
echo 'CorePostInstall.runAsSourceDeploy();' | sf apex run --target-org myorg
```

Then open **Org Checkup** on the **Org Checkup** tab ([Org Checkup](health-check.md)). Its **Settings**
finding, **Setup never ran for**, names Core and every module whose setup steps have not run;
choose **Finish Setup** there to run them for all of them at once. The same button is on each
module's row in **BarnCRM Settings**, **Modules**
(see [Module Manager](module-manager.md#when-a-modules-setup-never-ran)).

### Step 3: Set It Up

Open the BarnCRM app and follow [Getting Started](getting-started.md) on the home page. Its
first step, **Turn On BarnCRM**, also schedules BarnCRM's
nightly run as you: a package install schedules no job, because a
job scheduled during an install would run as Salesforce's install user, who holds no BarnCRM
permission set.

### Upgrading a Source Install

For the managed packages, how upgrades are delivered and what they never do is on
[Upgrades](upgrades.md); each package's version and install link is on
[Versions](../versions.md). The steps below are for a source install.

A release is installed the same way, with two differences:

1. **Removed items.** A deploy adds and updates but never deletes, so each release lists the
   items it removed in a destructive manifest. Build it from the release you have to the one
   you are installing, naming your modules:

   ```
   python3 scripts/org/build-destructive-manifest.py <your release> <new release> \
     --packages core,nonprofit --out destructive
   ```

   Then add `--post-destructive-changes destructive/destructiveChangesPost.xml --ignore-warnings`
   to the deploy (both commands in production). It lists any removed record type on screen:
   delete that one in Setup.
2. **What a release overwrites.** A release replaces every item BarnCRM ships, whole. A change
   you made to one of them is lost: a record page, page layout, list view, permission set,
   picklist value on a BarnCRM field, validation rule, flow template, or an object's sharing
   setting. Your records, everything saved in BarnCRM Settings, and items you made yourself
   are kept. So never edit a shipped item: clone it (a record page, a permission set, a list
   view) and change the clone.

If a deploy stops with "This schedulable class has jobs pending or in progress", delete
BarnCRM's jobs in Setup, **Scheduled Jobs**, and deploy again. Then run Core's setup step above,
and use the fix on Org Checkup's **Nightly Jobs Are Not Scheduled** finding (see
[Org Checkup](health-check.md)) to schedule them again. `deploy-packages.sh` does this for you.

### Moving to the Managed Packages Later

A source install cannot be upgraded in place to BarnCRM's managed packages: Salesforce has no way to turn installed source into a package. The move is the one
on [Moving a Pilot to the Managed Packages](moving-to-managed-packages.md): copy BarnCRM's
records off, remove the source install, install the packages and load the records back. Plan
for it before you put real data in.

## 3. A Five-Minute Walkthrough

1. Connect a sandbox: `sf org login web --alias trial --instance-url https://test.salesforce.com`.
   You see "Successfully authorized".
2. Run `python3 scripts/org/install-precheck.py trial --modules core`. You see one line per
   check and a Result line, for example "Result: 0 fail, 1 warn, 6 pass."
3. Read each WARN. A Labels or Apex WARN means the org is near a limit; a Test fit WARN names
   validation rules to look at before a production install.
4. Run `scripts/org/deploy-packages.sh trial --core-only`. Each stage prints as it deploys,
   then Core's setup steps run.
5. Open the BarnCRM app. The home page opens on Getting Started.

## 4. Common Mistakes

**The pre-check says "FAIL Names".** Your org already has an item with a name BarnCRM ships,
such as an Address object or a Deceased field on Contact. Do not install over it: a deploy
changes your item to BarnCRM's (or fails), and BarnCRM then reads and writes your records.
Rename your item, or leave out the module that ships the name, then run the pre-check again.

**The install stops with "Apex code character limit exceeded".** Your own code and BarnCRM's
do not fit in the Apex limit. Install fewer modules, or ask Salesforce support for more room
(see [More room for Apex code](#how-much-room-it-takes)).

**The production install runs your org's own tests and one of them fails.** The deploy ran
with the default test level. Run it again with `--test-level RunSpecifiedTests` and the test
list, as above.

### If a Test Fails

BarnCRM's tests create people and organizations. A validation rule or a required field you
added to Account or Contact can refuse those records and fail a test, which stops a production
install. BarnCRM's test data fills any required text, number, date or picklist field you added,
and saves past duplicate rules. It cannot fill a required lookup, and nothing lets a test skip
a validation rule. If a test fails on one of yours, the failure names the rule or field. Make
the rule skip your installing user while you install (for example, with a condition on the
user), or make the field required on the page layout instead of on the field, then validate
again. The pre-check's Test fit lines list what to look at before you start.

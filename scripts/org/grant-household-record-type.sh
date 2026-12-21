#!/usr/bin/env bash
# grant-household-record-type.sh <alias>
#
# Test orgs only. Makes the Household record type visible on the System Administrator profile,
# so the tests that create households through the API (the browser workflow tests and
# scale-test-tier1.sh) can. No BarnCRM permission set gives Household, by design: BarnCRM makes
# households in system mode. The profile's default Account record type is set to a business
# one (the org's own first active one that is neither a person type, Household nor
# BarnCRM_Organization, else BarnCRM_Organization), so a new account made on a page in the
# test org does not become a household.
#
# Safe to run again: a profile deploy that names only record type visibility changes nothing
# else on the profile. Called by create-scratch-org.sh. Run it by hand for a test org created
# before it existed. Never run it on a real org.

set -euo pipefail

ALIAS="${1:-}"
if [[ -z "$ALIAS" ]]; then
  echo "Usage: grant-household-record-type.sh <alias>" >&2
  exit 1
fi

API_VERSION="$(python3 -c 'import json; print(json.load(open("sfdx-project.json"))["sourceApiVersion"])')"

names() {
  sf data query --query "$1" --target-org "$ALIAS" --json 2>/dev/null |
    python3 -c 'import json,sys
data = json.load(sys.stdin)
for row in (data.get("result") or {}).get("records") or []:
    print(row["DeveloperName"])' || true
}

if [[ -z "$(names "SELECT DeveloperName FROM RecordType WHERE SobjectType = 'Account' AND DeveloperName = 'Household'")" ]]; then
  echo "No Household record type in ${ALIAS}; deploy Core first." >&2
  exit 1
fi

BUSINESS="$(names "SELECT DeveloperName FROM RecordType WHERE SobjectType = 'Account' AND IsPersonType = false AND IsActive = true AND DeveloperName NOT IN ('Household', 'BarnCRM_Organization') ORDER BY DeveloperName LIMIT 1")"
BUSINESS="${BUSINESS:-BarnCRM_Organization}"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/profiles"

cat >"$WORK/profiles/Admin.profile" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<Profile xmlns="http://soap.sforce.com/2006/04/metadata">
    <recordTypeVisibilities>
        <default>true</default>
        <recordType>Account.${BUSINESS}</recordType>
        <visible>true</visible>
    </recordTypeVisibilities>
    <recordTypeVisibilities>
        <default>false</default>
        <recordType>Account.Household</recordType>
        <visible>true</visible>
    </recordTypeVisibilities>
</Profile>
EOF

cat >"$WORK/package.xml" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<Package xmlns="http://soap.sforce.com/2006/04/metadata">
    <types>
        <members>Admin</members>
        <name>Profile</name>
    </types>
    <version>${API_VERSION}</version>
</Package>
EOF

echo "== Giving the System Administrator profile the Household record type in ${ALIAS} (default Account record type: ${BUSINESS}) =="
sf project deploy start --metadata-dir "$WORK" --target-org "$ALIAS" --wait 10

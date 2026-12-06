#!/usr/bin/env bash
# grant-person-record-type.sh <alias>
#
# Gives the System Administrator profile, and the Minimum Access - Salesforce profile the test
# users are on (TestUsers.testProfileId), the org's person account record types, so the tests
# that need real person accounts run there instead of failing. A Nonprofit Cloud
# trial, and some person account orgs, ship a Person Account record type that these profiles
# are not given; the platform then refuses every person account a test creates.
# PersonAccountTestShape fails a test in that state and names this script.
#
# Minimum Access also needs a business record type as its default before the platform accepts
# a person account default on it: the org's own business record type (the first active one
# that is neither a person type, Household nor Core's BarnCRM_Organization), else
# BarnCRM_Organization.
#
# Does nothing in an org without person accounts. Safe to run again: a profile deploy that
# names only record type visibility changes nothing else on the profile. The first person
# record type by developer name becomes each profile's person account default.
#
# Called by create-scratch-org.sh for the person-accounts and nonprofit-cloud shapes. Run it
# by hand for an existing org (barn-pa) that was created before it existed.

set -euo pipefail

ALIAS="${1:-}"
if [[ -z "$ALIAS" ]]; then
  echo "Usage: grant-person-record-type.sh <alias>" >&2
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

TYPES="$(names "SELECT DeveloperName FROM RecordType WHERE SobjectType = 'Account' AND IsPersonType = true AND IsActive = true ORDER BY DeveloperName")"

if [[ -z "$TYPES" ]]; then
  echo "No active person account record type in ${ALIAS}; nothing to grant."
  exit 0
fi

BUSINESS="$(names "SELECT DeveloperName FROM RecordType WHERE SobjectType = 'Account' AND IsPersonType = false AND IsActive = true AND DeveloperName NOT IN ('Household', 'BarnCRM_Organization') ORDER BY DeveloperName LIMIT 1")"
BUSINESS="${BUSINESS:-BarnCRM_Organization}"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/profiles"

# One profile's person record types, the first as its person account default.
person_visibilities() {
  local first=1 default name
  while IFS= read -r name; do
    [[ -z "$name" ]] && continue
    if [[ "$first" -eq 1 ]]; then default=true; first=0; else default=false; fi
    echo '    <recordTypeVisibilities>'
    echo '        <default>false</default>'
    echo "        <personAccountDefault>${default}</personAccountDefault>"
    echo "        <recordType>PersonAccount.${name}</recordType>"
    echo '        <visible>true</visible>'
    echo '    </recordTypeVisibilities>'
  done <<<"$TYPES"
}

{
  echo '<?xml version="1.0" encoding="UTF-8"?>'
  echo '<Profile xmlns="http://soap.sforce.com/2006/04/metadata">'
  person_visibilities
  echo '</Profile>'
} >"$WORK/profiles/Admin.profile"

{
  echo '<?xml version="1.0" encoding="UTF-8"?>'
  echo '<Profile xmlns="http://soap.sforce.com/2006/04/metadata">'
  echo '    <recordTypeVisibilities>'
  echo '        <default>true</default>'
  echo "        <recordType>Account.${BUSINESS}</recordType>"
  echo '        <visible>true</visible>'
  echo '    </recordTypeVisibilities>'
  person_visibilities
  echo '</Profile>'
} >"$WORK/profiles/Minimum Access - Salesforce.profile"

cat >"$WORK/package.xml" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<Package xmlns="http://soap.sforce.com/2006/04/metadata">
    <types>
        <members>Admin</members>
        <members>Minimum Access - Salesforce</members>
        <name>Profile</name>
    </types>
    <version>${API_VERSION}</version>
</Package>
EOF

echo "== Giving the System Administrator and Minimum Access - Salesforce profiles the person record types in ${ALIAS}: $(echo "$TYPES" | tr '\n' ' ')(business default on Minimum Access: ${BUSINESS}) =="
sf project deploy start --metadata-dir "$WORK" --target-org "$ALIAS" --wait 10

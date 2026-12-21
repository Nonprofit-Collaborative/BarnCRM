#!/usr/bin/env bash
# create-scratch-org.sh <shape> [alias] [--days N] [--no-sample-data] [--replace] [--resume]
#
# Creates a scratch org of the given shape, deploys Core, assigns Core's permission sets, and
# (for the platform-only shape) verifies that a Salesforce Platform license user can be given
# every Core permission set but the optional Salesforce-license ones. See
# docs/contributor-guide/scratch-orgs.md for the full explanation.
#
# Shapes (see config/scratch-defs/):
#   platform-only     Developer edition, no Sales/Service objects available to the org's
#                      standard users. See the PLATFORM-ONLY VERIFICATION comment below for why
#                      this shape needs an extra check that the others do not.
#   sales-cloud        Enterprise edition, standard Sales Cloud objects available.
#   npsp                Enterprise edition, NPSP installed on top (scripts/org/install-npsp.sh).
#   person-accounts     Enterprise edition with Person Accounts enabled.
#   nonprofit-cloud     Enterprise edition with Person Accounts and the Nonprofit Cloud
#                      feature. Needs a Dev Hub that carries the Nonprofit Cloud entitlement:
#                      an ordinary Developer Edition Dev Hub cannot create this shape, and
#                      says so by listing the features it can grant. See
#                      docs/contributor-guide/scratch-orgs.md before using it.
#   multi-currency      Developer edition with multiple currencies on, for the release gate
#                      once per version (scripts/org/release-gate.sh --multi-currency).

set -euo pipefail

usage() {
  echo "Usage: create-scratch-org.sh <shape> [alias] [--days N] [--no-sample-data] [--replace] [--resume]" >&2
  echo "  --resume     Finish an org that already exists (a run that stopped part way): skip" >&2
  echo "               creation and the Core deploy, then assign permission sets, verify and" >&2
  echo "               seed. Safe to repeat; a permission set already held is not an error." >&2
  echo "  --days N     1 to 30. Salesforce caps a scratch org at 30 days; there is no" >&2
  echo "               permanent scratch org. For a long lived development org use" >&2
  echo "               --days 30 --replace and re-run it monthly, or use a Developer" >&2
  echo "               Edition org instead. See docs/contributor-guide/scratch-orgs.md." >&2
  echo "  --replace    Delete an existing scratch org with the same alias first, so a" >&2
  echo "               refresh does not leave the old one consuming an active org slot." >&2
  echo "  shape: platform-only | sales-cloud | npsp | person-accounts | nonprofit-cloud | multi-currency" >&2
  exit 1
}

SHAPE="${1:-}"
[[ -z "$SHAPE" ]] && usage
shift || true

ALIAS=""
DAYS=7
LOAD_SAMPLE_DATA=1
REPLACE=0
RESUME=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --days)
      DAYS="${2:-7}"
      shift 2
      ;;
    --no-sample-data)
      LOAD_SAMPLE_DATA=0
      shift
      ;;
    --resume)
      RESUME=1
      shift
      ;;
    --replace)
      REPLACE=1
      shift
      ;;
    -*)
      echo "Unknown option: $1" >&2
      usage
      ;;
    *)
      if [[ -z "$ALIAS" ]]; then
        ALIAS="$1"
        shift
      else
        echo "Unexpected argument: $1" >&2
        usage
      fi
      ;;
  esac
done

DEF_FILE="config/scratch-defs/${SHAPE}.json"
if [[ ! -f "$DEF_FILE" ]]; then
  echo "Unknown shape '${SHAPE}'. Expected one of: platform-only, sales-cloud, npsp, person-accounts, nonprofit-cloud, multi-currency" >&2
  echo "(no scratch-def file found at ${DEF_FILE})" >&2
  exit 1
fi

if [[ -z "$ALIAS" ]]; then
  ALIAS="barncrm-${SHAPE}"
fi

# Salesforce caps a scratch org at 30 days and deletes it when it expires. Catching a
# larger number here says so plainly, rather than letting the API reject it later.
if ! [[ "$DAYS" =~ ^[0-9]+$ ]] || (( DAYS < 1 || DAYS > 30 )); then
  echo "--days must be between 1 and 30. Salesforce caps a scratch org at 30 days:" >&2
  echo "there is no permanent scratch org. For a long lived development org, use" >&2
  echo "--days 30 --replace and re-run this monthly, or use a Developer Edition org." >&2
  echo "See docs/contributor-guide/scratch-orgs.md, 'A development org that lasts'." >&2
  exit 1
fi

if [[ "$RESUME" -eq 1 && "$REPLACE" -eq 1 ]]; then
  echo "--resume and --replace cannot be combined: --resume keeps the existing org." >&2
  exit 1
fi

if [[ "$RESUME" -eq 1 ]]; then
  if ! sf org display --target-org "$ALIAS" >/dev/null 2>&1; then
    echo "--resume needs an existing org aliased ${ALIAS}; none found." >&2
    exit 1
  fi
  echo "== Resuming on the existing org ${ALIAS}: skipping creation and deploy =="
fi

if [[ "$REPLACE" -eq 1 ]]; then
  if sf org display --target-org "$ALIAS" >/dev/null 2>&1; then
    echo "== Deleting the existing org aliased ${ALIAS} (--replace) =="
    sf org delete scratch --target-org "$ALIAS" --no-prompt || true
  else
    echo "No existing org aliased ${ALIAS}; nothing to replace."
  fi
fi

if [[ "$RESUME" -eq 0 ]]; then
  echo "== Creating scratch org: shape=${SHAPE} alias=${ALIAS} days=${DAYS} =="
  sf org create scratch \
    --definition-file "$DEF_FILE" \
    --alias "$ALIAS" \
    --duration-days "$DAYS" \
    --set-default \
    --wait 15

  if [[ "$SHAPE" == "npsp" ]]; then
    echo "== Installing NPSP (shape=npsp) =="
    scripts/org/install-npsp.sh "$ALIAS"
  fi

  # Deployed in stages by one script, shared with continuous integration, so a failure names
  # a stage instead of leaving 982 components as suspects. See scripts/org/deploy-packages.sh.
  scripts/org/deploy-packages.sh "$ALIAS" --core-only
fi

echo "== Assigning Core permission sets to the default (deployment) user =="
PERMSET_DIR="packages/core/main/default/permissionsets"
FOUND_PERMSET=0
if [[ -d "$PERMSET_DIR" ]]; then
  for PS_FILE in "$PERMSET_DIR"/*.permissionset-meta.xml; do
    [[ -e "$PS_FILE" ]] || continue
    FOUND_PERMSET=1
    PS_NAME="$(basename "$PS_FILE" .permissionset-meta.xml)"
    echo "Assigning permission set: ${PS_NAME}"
    # The deploy's post-install can already have given the admin a set; Salesforce reports
    # that as a failure naming a duplicate assignment. That means "held", not an error.
    # Any other failure stays fatal.
    OUTPUT="$(sf org assign permset --name "$PS_NAME" --target-org "$ALIAS" 2>&1)" && STATUS=0 || STATUS=$?
    if grep -q "Duplicate PermissionSetAssignment" <<<"$OUTPUT"; then
      echo "Already assigned: ${PS_NAME}"
    elif [[ "$STATUS" -ne 0 ]]; then
      echo "$OUTPUT" >&2
      exit "$STATUS"
    else
      echo "$OUTPUT"
    fi
  done
fi
if [[ "$FOUND_PERMSET" -eq 0 ]]; then
  echo "no permission sets yet"
fi

# Person account shapes: the System Administrator profile is given the person record types,
# so the tests that need real person accounts run here. PersonAccountTestShape
# fails those tests in an org where this was not done.
if [[ "$SHAPE" == "person-accounts" || "$SHAPE" == "nonprofit-cloud" ]]; then
  scripts/org/grant-person-record-type.sh "$ALIAS"
fi

# The browser workflow tests and the scale test create households through the API, which
# needs the Household record type that no BarnCRM permission set gives (test orgs only).
scripts/org/grant-household-record-type.sh "$ALIAS"

# PLATFORM-ONLY VERIFICATION
#
# Scratch orgs always provision Sales Cloud objects regardless of the requested edition or
# features; there is no scratch-org setting that removes them. So the platform-only shape
# cannot be verified simply by inspecting what exists in the org. Instead we verify it two ways:
#   (a) a CI static check (scripts/ci/check-standard-objects.sh) that fails if any file under
#       packages/core (or any package, outside its listed dynamic classes) references a Sales/Service/Industries
#       object, so the source itself never depends on what a real Platform-only org lacks; and
#   (b) here, at org-creation time for the platform-only shape only: we create a user with the
#       "Salesforce Platform" user license and the "Standard Platform User" profile, then assign
#       every Core permission set to that user, except the optional sets that only a Salesforce
#       license can hold (Duplicate Manager, Access Manager). Salesforce
#       refuses a set that grants an object or user permission that license cannot have, which
#       is exactly the signal we want. scripts/org/check-platform-license.sh does this, tries
#       every set, names every refusal, and can be rerun on an existing org.
if [[ "$SHAPE" == "platform-only" ]]; then
  scripts/org/check-platform-license.sh "$ALIAS"
fi

# Turn On BarnCRM, as an administrator does on Getting Started: until it runs, BarnCRM's
# automation is off (no household for a new person) and the nonprofit modules stay hidden, so
# their sample data (funds, gifts) would not load and the browser workflows would fail.
echo "== Turning on BarnCRM (Getting Started, step one) =="
if ! sf apex run --target-org "$ALIAS" --file scripts/org/turn-on-barncrm.apex >/dev/null; then
  echo "Turn On BarnCRM failed; run scripts/org/turn-on-barncrm.apex by hand, or click it on Getting Started." >&2
fi
# The step saves settings as a metadata deployment; give it time to land before the load reads them.
sleep 60

if [[ "$LOAD_SAMPLE_DATA" -eq 1 ]]; then
  echo "== Seeding sample data =="
  scripts/org/seed-sample-data.sh "$ALIAS"
else
  echo "Skipping sample data (--no-sample-data)."
fi

echo "== Done =="
echo "Open the org with: sf org open --target-org ${ALIAS}"

# An expiry nobody has been told about is how a development org and its data get lost.
EXPIRY="$(sf org display --target-org "$ALIAS" --json 2>/dev/null |
  python3 -c 'import json,sys; print(json.load(sys.stdin)["result"].get("expirationDate",""))' 2>/dev/null || true)"
if [[ -n "$EXPIRY" ]]; then
  echo "This scratch org expires on ${EXPIRY} and is deleted by Salesforce that day."
  echo "Refresh it with: scripts/org/create-scratch-org.sh ${SHAPE} ${ALIAS} --days ${DAYS} --replace"
fi

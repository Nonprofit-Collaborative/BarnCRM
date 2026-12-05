#!/usr/bin/env bash
# seed-sample-data.sh <alias>
#
# Loads the sample data set (200 households, 440 contacts, 25 organizations, their
# connections and affiliations, and the Giving gifts where Giving is installed) into the
# target org and waits for it to actually finish.
#
# The loader is the optional BarnCRM Sample Data package (packages/sampledata). A source-deployed org without it (a --core-only
# build) gets it deployed here first, since it depends on Core alone.
#
# SampleDataLoader.load() runs as Batch Apex (SampleDataStageBatch, one stage per execute:
# the accounts, each chunk of contacts, the connections, then each module's stages in a
# batch of their own), so the Apex call returns as soon as the batch is queued, not once
# loading is done. Stage one
# inserts all 200 households in a single DML, so counting households proves nothing about
# the contacts. This polls both the contact count (target read from the generated JSON)
# and AsyncApexJob, and reports success only when every contact is in and no load job is
# still queued or running. See docs/admin-guide/sample-data.md and data/sample/README.md.
#
# Safe to call before scripts/org/load-sample-data.apex exists; it just prints a note
# and exits successfully so callers (create-scratch-org.sh) do not fail.
#
# --namespace <ns> is for an org where BarnCRM is installed as a namespaced package
# (scripts/org/package-upgrade-test.sh): the loader is called through the global entry point
# <ns>.BarnInstallCheck.loadSampleData() (a subscriber cannot see public classes) and
# the fields polled carry the <ns>__ prefix. Without it, the loader is called unprefixed and the
# org's own namespace is read from the org: none for a plain source deploy, or the prefix in the
# org that owns the namespace, whose loader then counts as present and whose polled fields
# carry that prefix.

set -euo pipefail

ALIAS="${1:-}"
NAMESPACE=""
if [[ "${2:-}" == "--namespace" ]]; then
  NAMESPACE="${3:-}"
fi
P="${NAMESPACE:+${NAMESPACE}__}"

if [[ -z "$ALIAS" || ( "${2:-}" == "--namespace" && -z "$NAMESPACE" ) ]]; then
  echo "Usage: seed-sample-data.sh <org-alias> [--namespace <ns>]" >&2
  exit 1
fi

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
APEX_FILE="$REPO_ROOT/scripts/org/load-sample-data.apex"
if [[ -n "$NAMESPACE" && -f "$APEX_FILE" ]]; then
  APEX_FILE="$(mktemp -t barn-seed-XXXXXX)"
  trap 'rm -f "$APEX_FILE"' EXIT
  printf '%s.BarnInstallCheck.loadSampleData();\n' "$NAMESPACE" >"$APEX_FILE"
fi
SAMPLE_JSON="$REPO_ROOT/packages/sampledata/main/default/staticresources/SampleData.json"
POLL_INTERVAL_SECONDS=5
# The chain is longer than it was: five contact chunks, the connection stage, and then the
# Giving stages (reference data plus one job per hundred gifts), each waiting its turn in
# the queue, so a scratch org with Giving installed needs minutes rather than one minute.
MAX_WAIT_SECONDS=900

if [[ ! -f "$APEX_FILE" ]]; then
  echo "sample data not yet available"
  exit 0
fi

# The expected contact count is the number of household members in the generated
# resource, so it never drifts from the data the loader actually inserts.
EXPECTED_CONTACTS="$(node -e "
  const fs = require('fs');
  const data = JSON.parse(fs.readFileSync(process.argv[1], 'utf8'));
  const total = data.households.reduce((sum, h) => sum + h.members.length, 0);
  console.log(total);
" "$SAMPLE_JSON")"

# Reads a COUNT() query result from the sf CLI JSON envelope, 0 if anything went wrong.
count_query() {
  sf data query --target-org "$ALIAS" --query "$1" --json | node -e "
    let data = '';
    process.stdin.on('data', (chunk) => { data += chunk; });
    process.stdin.on('end', () => {
      try {
        console.log(JSON.parse(data).result.totalSize);
      } catch (e) {
        console.log(0);
      }
    });
  "
}

# The org's own namespace: empty for a source deploy without one, the prefix for the org that
# owns a namespace (where every class, field and loader carries it). Read from the namespace of
# Core's NamespaceUtil class; a copy with no namespace wins, so a plain source deploy reads empty.
org_namespace() {
  sf data query --target-org "$ALIAS" \
    --query "SELECT NamespacePrefix FROM ApexClass WHERE Name = 'NamespaceUtil'" --json | node -e "
    let data = '';
    process.stdin.on('data', (chunk) => { data += chunk; });
    process.stdin.on('end', () => {
      try {
        const prefixes = JSON.parse(data).result.records.map((r) => r.NamespacePrefix || '');
        console.log(prefixes.length && !prefixes.includes('') ? prefixes[0] : '');
      } catch (e) {
        console.log('');
      }
    });
  "
}

if [[ -z "$NAMESPACE" ]]; then
  # In the namespace's own org the loader runs unprefixed in anonymous Apex, but the API only
  # accepts the prefixed field names, so the polled fields take the org's namespace.
  ORG_NS="$(org_namespace)"
  P="${ORG_NS:+${ORG_NS}__}"
  if [[ -n "$ORG_NS" ]]; then
    LOADER_NS="NamespacePrefix = '${ORG_NS}'"
  else
    LOADER_NS="NamespacePrefix = null"
  fi
  LOADERS="$(count_query "SELECT COUNT() FROM ApexClass WHERE Name = 'SampleDataLoader' AND ${LOADER_NS}")"
  if [[ "$LOADERS" -eq 0 ]]; then
    echo "The Sample Data package is not in ${ALIAS} yet; deploying packages/sampledata..."
    # From a staged copy with Apex indentation removed; STRIP_APEX_INDENT=0 deploys as written.
    if [[ "${STRIP_APEX_INDENT:-1}" != 0 ]]; then
      STAGE="$(mktemp -d "${TMPDIR:-/tmp}/barn-stage.XXXXXX")"
      python3 "$REPO_ROOT/scripts/packaging/strip-apex-indent.py" --root "$REPO_ROOT" --stage "$STAGE" >/dev/null
      (cd "$STAGE" && sf project deploy start --target-org "$ALIAS" --source-dir packages/sampledata --wait 30)
      rm -rf "$STAGE"
    else
      sf project deploy start --target-org "$ALIAS" --source-dir "$REPO_ROOT/packages/sampledata" --wait 30
    fi
    printf '%s\n' 'new SampleDataPostInstall().runSetup(UserInfo.getUserId());' |
      sf apex run --target-org "$ALIAS" >/dev/null
  fi
fi

echo "Starting the sample data load in ${ALIAS} (runs in the background as Batch Apex)..."
sf apex run --target-org "$ALIAS" --file "$APEX_FILE"

echo "Waiting for ${EXPECTED_CONTACTS} sample contacts and for the load jobs to finish (up to ${MAX_WAIT_SECONDS}s)..."

# Every stage, Core's and Giving's, runs in SampleDataStageBatch, and each batch queues the
# next before it ends: waiting only on the contact stages would report success while the
# connections and the gifts were still being written.
RUNNING_JOB_QUERY="SELECT COUNT() FROM AsyncApexJob WHERE ApexClass.Name = 'SampleDataStageBatch' AND JobType = 'BatchApex' AND Status IN ('Queued', 'Preparing', 'Processing', 'Holding')"

ELAPSED=0
while [[ "$ELAPSED" -lt "$MAX_WAIT_SECONDS" ]]; do
  CONTACTS="$(count_query "SELECT COUNT() FROM Contact WHERE ${P}Sample_Data__c = true")"
  RUNNING_JOBS="$(count_query "$RUNNING_JOB_QUERY")"

  echo "  ${CONTACTS} / ${EXPECTED_CONTACTS} contacts loaded, ${RUNNING_JOBS} load job(s) still running (${ELAPSED}s elapsed)"

  if [[ "$CONTACTS" -ge "$EXPECTED_CONTACTS" && "$RUNNING_JOBS" -eq 0 ]]; then
    HOUSEHOLDS="$(count_query "SELECT COUNT() FROM Account WHERE ${P}Sample_Data__c = true AND RecordType.DeveloperName = 'Household'")"
    ORGANIZATIONS="$(count_query "SELECT COUNT() FROM Account WHERE ${P}Sample_Data__c = true AND ${P}Is_Organization_Account__c = true")"
    echo "Sample data load complete: ${HOUSEHOLDS} households, ${CONTACTS} contacts, ${ORGANIZATIONS} organizations."
    exit 0
  fi

  sleep "$POLL_INTERVAL_SECONDS"
  ELAPSED=$((ELAPSED + POLL_INTERVAL_SECONDS))
done

echo "Sample data load did not finish within ${MAX_WAIT_SECONDS}s." >&2
echo "Check Setup > Apex Jobs, or open the Sample Data tab in the org, for progress." >&2
exit 1

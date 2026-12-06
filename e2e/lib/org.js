// Calls to the sf CLI for the org under test. The front-door URL carries a session id: it is
// returned to the caller only, and no error raised here ever includes it or the CLI's output.

const { execFileSync } = require('child_process');
const { namer } = require('./names');

const API_VERSION = 'v62.0';

function sfJson(args, what) {
  let out;
  try {
    out = execFileSync('sf', [...args, '--json'], {
      encoding: 'utf8',
      stdio: ['ignore', 'pipe', 'ignore'],
      maxBuffer: 64 * 1024 * 1024
    });
  } catch (error) {
    // execFileSync's error carries stdout, which for `org open` is the session URL.
    throw new Error(`sf CLI failed: ${what} (exit ${error.status}). Is the alias authorized?`);
  }
  try {
    return JSON.parse(out);
  } catch {
    throw new Error(`sf CLI returned output that is not JSON: ${what}.`);
  }
}

/** A one-time sign-in URL for the org's default user. Never log or store it. */
function frontDoorUrl(alias) {
  const result = sfJson(['org', 'open', '-o', alias, '--url-only'], `org open -o ${alias}`).result;
  if (!result || !result.url) {
    throw new Error(`sf org open gave no URL for ${alias}.`);
  }
  return result.url;
}

function queryNames(alias, soql, tooling) {
  const args = ['data', 'query', '-o', alias, '-q', soql];
  if (tooling) {
    args.push('--use-tooling-api');
  }
  const json = sfJson(args, `data query on ${alias}`);
  return (json.result.records || []).map((record) => record.Name || record.DeveloperName);
}

/**
 * BarnCRM's namespace in the org: '' when it is source-deployed without one, the prefix in the
 * org that owns the namespace or has the managed packages installed. E2E_NAMESPACE, when set
 * (even to ''), wins over the org. Read from the namespace of Core's NamespaceUtil class; a copy
 * with no namespace wins over an installed one.
 */
function orgNamespace(alias) {
  if (process.env.E2E_NAMESPACE !== undefined) {
    return process.env.E2E_NAMESPACE.trim();
  }
  const soql = "SELECT NamespacePrefix FROM ApexClass WHERE Name = 'NamespaceUtil'";
  const json = sfJson(['data', 'query', '-o', alias, '-q', soql], `data query on ${alias}`);
  const prefixes = (json.result.records || []).map((record) => record.NamespacePrefix || '');
  return prefixes.length && !prefixes.includes('') ? prefixes[0] : '';
}

/**
 * What the org holds, read once per run: BarnCRM's namespace, the tabs that exist
 * (TabDefinition), the tabs the running user can see (the REST tabs describe), and BarnCRM's
 * apps (AppDefinition in that namespace, or unpackaged). Every name is as the org spells it,
 * namespace included; compare against names qualified with e2e/lib/names.js.
 */
function orgShape(alias) {
  const namespace = orgNamespace(alias);
  if (namespace && !/^[A-Za-z][A-Za-z0-9]*$/.test(namespace)) {
    throw new Error(`Not a namespace prefix: ${namespace}`);
  }
  const allTabs = queryNames(alias, 'SELECT Name FROM TabDefinition WHERE IsCustom = true', true);
  // `sf api request rest` prints the response body itself, not a --json envelope.
  let visible;
  try {
    visible = JSON.parse(
      execFileSync(
        'sf',
        ['api', 'request', 'rest', `/services/data/${API_VERSION}/tabs`, '-o', alias],
        {
          encoding: 'utf8',
          stdio: ['ignore', 'pipe', 'ignore'],
          maxBuffer: 64 * 1024 * 1024
        }
      )
    ).map((tab) => tab.name);
  } catch {
    throw new Error(`Could not read the tabs the user of ${alias} can see.`);
  }
  const appNamespace = namespace ? `'${namespace}'` : 'null';
  const apps = queryNames(
    alias,
    `SELECT DeveloperName FROM AppDefinition WHERE NamespacePrefix = ${appNamespace}`,
    false
  ).map(namer(namespace).app);
  return {
    namespace,
    allTabs,
    visibleTabs: visible,
    apps,
    switchesOn: switchesOn(alias, namespace)
  };
}

/** The tool switches the tool tabs open with: a tab of a tool that is off shows an off panel. */
const TOOL_SWITCHES = ['Data_Manager_Enabled', 'Duplicate_Manager_Enabled'];

/** The tool switches saved on in BarnCRM Settings, by row name. An unsaved switch is off. */
function switchesOn(alias, namespace) {
  const names = namer(namespace);
  const value = names.object('Value__c');
  const soql =
    `SELECT DeveloperName, ${value} FROM ${names.object('Setting_Value__mdt')} ` +
    `WHERE DeveloperName IN ('${TOOL_SWITCHES.join("','")}')`;
  const json = sfJson(['data', 'query', '-o', alias, '-q', soql], `data query on ${alias}`);
  return (json.result.records || [])
    .filter((record) => String(record[value] || '').includes('true'))
    .map((record) => record.DeveloperName);
}

module.exports = { frontDoorUrl, orgNamespace, orgShape };

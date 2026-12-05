// Records for the workflow tests: test data made before a journey, the check of what a journey
// saved, and the cleanup after it. Calls go through the sf CLI with the alias the run already
// signed in with, so no session id, token or URL is ever read, printed or stored here. Errors
// carry the CLI's own error message only (it never holds the session).
//
// Names are the repository's (Gift__c, Donor_Contact__c, Household__r.Name); every custom name
// in a query, an object name or a field key is qualified for the org (e2e/lib/names.js), so the
// same call works with and without a namespace.

const { execFileSync } = require('child_process');
const { namer } = require('./names');

const API_VERSION = 'v62.0';
// A custom name the namespace applies to: objects, fields, relationships, metadata types, events.
const CUSTOM_NAME = /\b([A-Za-z][A-Za-z0-9_]*?__(?:c|r|mdt|e))\b/g;
// `sf api request rest` colors its JSON; plain output parses.
const PLAIN_ENV = { ...process.env, FORCE_COLOR: '0', NO_COLOR: '1' };
// eslint-disable-next-line no-control-regex
const ANSI = /\u001b\[[0-9;]*m/g;
const stripColor = (text) => String(text || '').replace(ANSI, '');

class OrgApi {
  constructor(alias, namespace) {
    this.alias = alias;
    this.names = namer(namespace);
    this.ns = namespace || '';
  }

  /** A repository name (field, object or relationship) as the org spells it. */
  name(apiName) {
    if (!this.ns || apiName.startsWith(`${this.ns}__`)) {
      return apiName;
    }
    return /__(c|r|mdt|e)$/.test(apiName) ? `${this.ns}__${apiName}` : apiName;
  }

  /** Every custom name in a SOQL statement qualified; quoted values are left alone. */
  soql(statement) {
    return statement
      .split(/('(?:[^'\\]|\\.)*')/)
      .map((part, index) =>
        index % 2 ? part : part.replace(CUSTOM_NAME, (match) => this.name(match))
      )
      .join('');
  }

  /** A record's fields with every key qualified. */
  fields(values) {
    return Object.fromEntries(
      Object.entries(values).map(([key, value]) => [this.name(key), value])
    );
  }

  /** A field read back from a record by its repository name. */
  get(record, field) {
    if (!record) {
      return undefined;
    }
    const parts = field.split('.');
    let value = record;
    for (const part of parts) {
      value = value == null ? undefined : value[this.name(part)];
    }
    return value;
  }

  run(args, what) {
    let out;
    try {
      out = execFileSync('sf', [...args, '-o', this.alias, '--json'], {
        encoding: 'utf8',
        stdio: ['ignore', 'pipe', 'ignore'],
        maxBuffer: 64 * 1024 * 1024,
        env: PLAIN_ENV
      });
    } catch (error) {
      // A failed command still prints its JSON error on stdout; its message holds no session.
      out = error.stdout || '';
      let message = `exit ${error.status}`;
      try {
        message = JSON.parse(out).message || message;
      } catch {
        // Not JSON: keep the exit code only.
      }
      throw new Error(`sf CLI failed: ${what}: ${String(message).split('\n')[0]}`);
    }
    return JSON.parse(out);
  }

  /** A REST call: the parsed response body. `headers` are extra "Name: value" request headers. */
  rest(method, path, body, headers = []) {
    const args = [
      'api',
      'request',
      'rest',
      `/services/data/${API_VERSION}${path}`,
      '--method',
      method
    ];
    headers.forEach((header) => args.push('--header', header));
    if (body !== undefined) {
      args.push('--body', JSON.stringify(body));
    } else if (method === 'DELETE') {
      // The CLI refuses a DELETE with no body ("No 'mode' found in 'body' entry").
      args.push('--body', '{}');
    }
    let out;
    try {
      out = execFileSync('sf', [...args, '-o', this.alias], {
        encoding: 'utf8',
        stdio: ['ignore', 'pipe', 'ignore'],
        maxBuffer: 64 * 1024 * 1024,
        env: PLAIN_ENV
      });
    } catch (error) {
      const text = stripColor(error.stdout).slice(0, 400);
      throw new Error(`REST ${method} ${path.split('?')[0]} failed: ${text}`);
    }
    out = stripColor(out);
    const parsed = out.trim() ? JSON.parse(out) : null;
    // An error answer is a list of { errorCode, message }, whether or not the CLI exited non-zero.
    if (Array.isArray(parsed) && parsed.length && parsed[0] && parsed[0].errorCode) {
      throw new Error(`REST ${method} ${path.split('?')[0]} failed: ${parsed[0].message}`);
    }
    return parsed;
  }

  /** The records a SOQL query returns (every page). */
  query(statement) {
    const json = this.run(['data', 'query', '-q', this.soql(statement)], 'data query');
    return (json.result && json.result.records) || [];
  }

  /** The first record a query returns, or undefined. */
  one(statement) {
    return this.query(statement)[0];
  }

  /** Creates one record and returns its id. `options` as for createMany. */
  create(object, values, options) {
    return this.createMany(object, [values], options)[0];
  }

  /**
   * Creates records of one object in one call and returns their ids, in order. A RecordTypeId
   * must be one the running user is given (the test user holds the BarnCRM Account record
   * types; see docs/testing-guide/browser-workflow-tests.md). `allowDuplicates` saves a record
   * an org duplicate rule would only alert on (the duplicate test's twin).
   */
  createMany(object, rows, { allowDuplicates = false } = {}) {
    const type = this.names.object(object);
    const records = rows.map((values) => ({ attributes: { type }, ...this.fields(values) }));
    const headers = allowDuplicates ? ['Sforce-Duplicate-Rule-Header: allowSave=true'] : [];
    const results = this.rest('POST', '/composite/sobjects', { allOrNone: true, records }, headers);
    return results.map((result) => {
      if (!result.success) {
        const why = (result.errors || []).map((error) => error.message).join('; ');
        throw new Error(`Could not create ${object}: ${why}`);
      }
      return result.id;
    });
  }

  /** Updates one record. */
  update(object, id, values) {
    this.rest('PATCH', `/sobjects/${this.names.object(object)}/${id}`, this.fields(values));
  }

  /**
   * Deletes records by id, 200 at a time, and returns the ids that could not be deleted with
   * why. An id already gone counts as deleted.
   */
  remove(ids) {
    const failed = [];
    const list = [...new Set(ids.filter(Boolean))];
    for (let at = 0; at < list.length; at += 200) {
      const chunk = list.slice(at, at + 200);
      const results = this.rest(
        'DELETE',
        `/composite/sobjects?allOrNone=false&ids=${chunk.join(',')}`
      );
      (results || []).forEach((result, index) => {
        const gone = (result.errors || []).some(
          (error) => error.statusCode === 'ENTITY_IS_DELETED'
        );
        if (!result.success && !gone) {
          const why = (result.errors || []).map((error) => error.message).join('; ');
          failed.push(`${chunk[index]} (${why})`);
        }
      });
    }
    return failed;
  }

  /** A record type's id by object and developer name, or undefined. */
  recordTypeId(object, developerName) {
    const row = this.one(
      `SELECT Id FROM RecordType WHERE SobjectType = '${this.names.object(object)}' ` +
        `AND DeveloperName = '${developerName}' AND IsActive = true`
    );
    return row && row.Id;
  }
}

module.exports = { OrgApi };

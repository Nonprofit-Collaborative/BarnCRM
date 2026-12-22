/* global __dirname */
// Which navigation group the shipped rows put a page in: every row of a page agrees.
import { readdirSync, readFileSync } from 'fs';
import { join } from 'path';

const PACKAGES = join(__dirname, '..', '..', '..', '..', '..', '..');

const valueOf = (xml, field) =>
  (xml.match(new RegExp(`<field>${field}</field>\\s*<value[^>]*>([^<]*)<`)) || [])[1];

function groupsByPage() {
  const groups = {};
  readdirSync(PACKAGES).forEach((name) => {
    const folder = join(PACKAGES, name, 'main', 'default', 'customMetadata');
    let files;
    try {
      files = readdirSync(folder);
    } catch {
      return;
    }
    files
      .filter((file) => file.startsWith('Setting_Definition.'))
      .forEach((file) => {
        const xml = readFileSync(join(folder, file), 'utf8');
        const page = valueOf(xml, 'Section__c');
        const group = valueOf(xml, 'Group__c');
        if (group) {
          groups[page] = new Set([...(groups[page] || []), group]);
        }
      });
  });
  return groups;
}

describe('BarnCRM Settings page groups', () => {
  const groups = groupsByPage();

  it.each([
    ['Payments', 'Organization'],
    ['Events', 'Activities'],
    ['Projects', 'Activities']
  ])('lists %s under %s', (page, group) => {
    expect([...groups[page]]).toEqual([group]);
  });
});

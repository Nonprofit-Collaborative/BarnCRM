/**
 * Matches the JSON text a component sends to Apex in place of an object:
 *
 *   import { jsonContaining } from 'barn/jsonText';
 *   ...
 *   expect(save).toHaveBeenCalledWith({ draftJson: jsonContaining({ aggregate: 'SUM' }) });
 *
 * An @AuraEnabled method takes JSON text rather than an Apex class, because a namespaced org
 * fills an Apex-class parameter with empty values (scripts/ci/check-aura-param-types.py). The
 * matcher parses the text and compares it the way expect.objectContaining does; given an array,
 * it compares the parsed array with expect.arrayContaining of each item's objectContaining.
 */
function jsonContaining(expected) {
  const shape = Array.isArray(expected)
    ? expect.arrayContaining(expected.map((item) => expect.objectContaining(item)))
    : expect.objectContaining(expected);
  return {
    asymmetricMatch(text) {
      if (typeof text !== 'string') {
        return false;
      }
      try {
        return shape.asymmetricMatch(JSON.parse(text));
      } catch {
        return false;
      }
    },
    toString() {
      return 'JSON text containing';
    },
    toAsymmetricMatcher() {
      return `JSON text containing ${JSON.stringify(expected)}`;
    }
  };
}

/** The value of the JSON text an Apex mock was called with, parsed. */
function parsed(text) {
  expect(typeof text).toBe('string');
  return JSON.parse(text);
}

module.exports = { jsonContaining, parsed };

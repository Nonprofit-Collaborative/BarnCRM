import { createElement } from 'lwc';
import StandardAccessCheck from 'c/standardAccessCheck';
import getMissingStandardAccess from '@salesforce/apex/AccessController.getMissingStandardAccess';
import { clearHelpTextForTest, setHelpTextForTest } from 'c/barnHelpText';
import { expectAccessible } from 'barn/a11y';

jest.mock(
  '@salesforce/apex/AccessController.getMissingStandardAccess',
  () => ({ default: jest.fn() }),
  { virtual: true }
);

const DAVID_ID = '005000000000002AAA';
const MISSING = ['Contacts: Create, Edit', 'User permissions: Run Reports'];

function answer(missingStandardAccess) {
  return { success: true, userName: 'David Okafor', missingStandardAccess };
}

function build() {
  const element = createElement('c-standard-access-check', { is: StandardAccessCheck });
  element.userId = DAVID_ID;
  document.body.appendChild(element);
  return element;
}

// One turn of the event loop lets the Apex promise and the re-render both finish.
function settle() {
  // eslint-disable-next-line @lwc/lwc/no-async-operation
  return new Promise((resolve) => setTimeout(resolve, 0));
}

function byId(element, id) {
  return element.shadowRoot.querySelector(`[data-id="${id}"]`);
}

function textsOf(element, id) {
  return [...element.shadowRoot.querySelectorAll(`[data-id="${id}"]`)].map(
    (item) => item.textContent
  );
}

describe('c-standard-access-check', () => {
  beforeEach(() => {
    setHelpTextForTest({
      Core_Access_StandardComplete: 'Nothing is missing: {0}.',
      Core_Access_StandardMissing: 'Until {0} has it.',
      Core_Access_StandardStep4: 'Choose {0}.'
    });
  });

  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    clearHelpTextForTest();
    jest.clearAllMocks();
  });

  it('lists what the person lacks with the Setup steps that give it', async () => {
    getMissingStandardAccess.mockResolvedValue(answer(MISSING));
    const element = build();
    await settle();

    expect(getMissingStandardAccess).toHaveBeenCalledWith({ userId: DAVID_ID });
    const notice = byId(element, 'standard-missing');
    expect(notice.variant).toBe('warning');
    expect(notice.title).toBe('c.Core_Access_StandardNeededTitle');
    expect(notice.message).toBe('Until David Okafor has it.');
    expect(textsOf(element, 'standard-missing-line')).toEqual(MISSING);
    const steps = textsOf(element, 'standard-step');
    expect(steps).toHaveLength(5);
    expect(steps[3]).toBe('Choose David Okafor.');
    expect(byId(element, 'standard-setup-link').getAttribute('href')).toBe(
      '/lightning/setup/PermSets/home'
    );
    expect(byId(element, 'standard-complete')).toBeNull();
    await expectAccessible(element);
  });

  it('says in one line that nothing is missing', async () => {
    getMissingStandardAccess.mockResolvedValue(answer([]));
    const element = build();
    await settle();

    const notice = byId(element, 'standard-complete');
    expect(notice.variant).toBe('success');
    expect(notice.message).toBe('Nothing is missing: David Okafor.');
    expect(byId(element, 'standard-missing')).toBeNull();
    expect(textsOf(element, 'standard-step')).toHaveLength(0);
    await expectAccessible(element);
  });

  it('checks again after the admin made the change in Setup', async () => {
    getMissingStandardAccess.mockResolvedValueOnce(answer(MISSING)).mockResolvedValue(answer([]));
    const element = build();
    await settle();

    byId(element, 'standard-check-again').click();
    await settle();

    expect(getMissingStandardAccess).toHaveBeenCalledTimes(2);
    expect(byId(element, 'standard-complete')).not.toBeNull();
  });

  it('never claims nothing is missing when it could not check', async () => {
    getMissingStandardAccess.mockResolvedValueOnce({ success: false, message: 'Not readable.' });
    const refused = build();
    await settle();
    expect(byId(refused, 'standard-problem').message).toBe('Not readable.');
    expect(byId(refused, 'standard-complete')).toBeNull();

    getMissingStandardAccess.mockRejectedValueOnce(new Error('offline'));
    const failed = build();
    await settle();
    expect(byId(failed, 'standard-problem').message).toBe('c.Core_Access_StandardUnreadable');
  });
});

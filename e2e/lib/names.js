// Names as the org under test spells them. The suite names apps, tabs, objects and components
// as the repository does (BarnCRM_Admin_Console, Find, Gift__c, c-health-check-panel); an org
// that owns a namespace, or has BarnCRM installed as a namespaced package, spells them with the
// namespace (<ns>__BarnCRM_Admin_Console, <ns>__Find, <ns>__Gift__c, <ns>-health-check-panel).
// Every lib and spec qualifies a repository name here, so one suite runs on both kinds of org.

// A custom object, custom metadata type, platform event, big object or external object.
const CUSTOM_OBJECT = /__(c|mdt|e|b|x)$/;

/** The qualifiers for a namespace; an empty or missing namespace leaves every name as it is. */
function namer(namespace) {
  const ns = namespace || '';
  const prefix = ns ? `${ns}__` : '';
  const qualified = (name) => !ns || name.startsWith(prefix);

  /** An app's or a custom tab's developer name. Standard tabs (standard-Contact) stay as they are. */
  const component = (name) => {
    return qualified(name) || name.startsWith('standard-') ? name : `${prefix}${name}`;
  };

  /** An object API name: custom objects take the prefix, standard objects (Contact) do not. */
  const object = (name) => {
    return qualified(name) || !CUSTOM_OBJECT.test(name) ? name : `${prefix}${name}`;
  };

  /**
   * A path inside an app: the tab of a Lightning page tab (/n/<Tab>), the object of an object
   * page (/o/<Object>/...), and page state keys (c__section) take the namespace.
   */
  const path = (pagePath) => {
    if (!ns) {
      return pagePath;
    }
    const at = pagePath.indexOf('?');
    const route = at < 0 ? pagePath : pagePath.slice(0, at);
    const query = at < 0 ? '' : pagePath.slice(at);
    return (
      route
        .replace(/^\/n\/([^/]+)/, (match, tab) => `/n/${component(tab)}`)
        .replace(/^\/o\/([^/]+)/, (match, name) => `/o/${object(name)}`) +
      query.replace(/([?&])c__/g, `$1${prefix}`)
    );
  };

  /** The URL path that opens an app: /lightning/app/c__<App>, or <ns>__<App>. */
  const appPath = (app) => `/lightning/app/${ns ? component(app) : `c__${app}`}`;

  /**
   * A CSS selector's component elements: c-name matches c-name or <ns>-name. The namespace's
   * own org renders its components as c-name (seen on barn-ns, 2026-11-28); an org that
   * installed the package renders them as <ns>-name.
   */
  const tag = (selector) => {
    return ns
      ? selector.replace(/(^|[\s>+~,(])c-([a-z][a-z0-9-]*)/g, `$1:is(c-$2, ${ns}-$2)`)
      : selector;
  };

  return { namespace: ns, app: component, tab: component, object, path, appPath, tag };
}

module.exports = { namer };

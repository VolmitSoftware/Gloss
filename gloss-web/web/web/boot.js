// Colours, language and direction of the page before the program is there. The
// program sets the same values again when it starts.
(() => {
  // tool/site.py writes the list of hui_localizations.dart here.
  const locales = [/* locales */];
  const read = key => { try { return localStorage.getItem(key); } catch (_) { return null; } };
  const root = document.documentElement;
  const set = (selector, name, value) => document.querySelector(selector).setAttribute(name, value);

  const theme = read('gloss.theme') || read('holoui.theme');
  const dark = theme === 'dark' || theme !== 'light' && matchMedia('(prefers-color-scheme: dark)').matches;
  root.classList.toggle('dark', dark);
  set('meta[name=theme-color]', 'content', getComputedStyle(root).getPropertyValue('--ground').trim());

  // The rules of matchHuiLocale.
  const plain = tag => (tag || '').trim().replaceAll('_', '-').toLowerCase();
  const find = tag => {
    const wanted = plain(tag);
    const parts = wanted.split('-');
    const code = parts[0] === 'zh' && parts.some(part => ['tw', 'hk', 'mo', 'hant'].includes(part)) ? 'zh-tw' : wanted;
    return locales.find(locale => plain(locale.code) === code || plain(locale.tag) === code)
      || locales.find(locale => plain(locale.code).split('-')[0] === parts[0]);
  };
  const languages = navigator.languages && navigator.languages.length ? navigator.languages : [navigator.language];
  const locale = [read('gloss.locale'), ...languages].map(find).find(Boolean) || locales[0];
  root.lang = locale.tag;
  root.dir = locale.rtl ? 'rtl' : 'ltr';
  set('link[rel=manifest]', 'href', 'manifests/' + locale.code + '.webmanifest');
})();

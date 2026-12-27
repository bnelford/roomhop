// Runs before index.html's own scripts. Connects the web page to the iOS app.
// Swift prepends `const SAVED = {key: value, …};` and wraps everything in a function.

const PREFIX = 'roomhop:'; // every key src/app.js stores
const post = message => window.webkit.messageHandlers.app.postMessage(message);

// Read by src/app.js. pageURL is what share links and room signs point at.
window.RoomHopApp = {
  pageURL: 'https://bnelford.github.io/roomhop/',
  ready: () => post({ type: 'ready' }), // the first screen is drawn: lift the splash
  scan: () => post({ type: 'scan' }),
  allowReminders: () => window.webkit.messageHandlers.allowReminders.postMessage(null), // → Promise<boolean>
  setReminders: list => post({ type: 'reminders', list }),
};

// ---------- Storage: the app's file is the source of truth ----------
const items = new Map(Object.entries(SAVED));
const { getItem, setItem, removeItem } = Storage.prototype;
const ours = key => String(key).startsWith(PREFIX);
Storage.prototype.getItem = function (key) {
  return ours(key) ? items.get(String(key)) ?? null : getItem.call(this, key);
};
Storage.prototype.setItem = function (key, value) {
  if (!ours(key)) return setItem.call(this, key, value);
  items.set(String(key), String(value));
  post({ type: 'set', key: String(key), value: String(value) });
};
Storage.prototype.removeItem = function (key) {
  if (!ours(key)) return removeItem.call(this, key);
  items.delete(String(key));
  post({ type: 'remove', key: String(key) });
};

// ---------- Share sheet and clipboard ----------
// WebKit may withhold these from pages that aren't on https, so the app always supplies them.
const define = (name, value) => Object.defineProperty(navigator, name, { value, configurable: true });
define('share', async ({ title, url }) => post({ type: 'share', title: title ?? '', url }));
define('clipboard', { writeText: async text => post({ type: 'copy', text: String(text) }) });

// ---------- Print: room signs, one image per page ----------
// WebKit's own print layout splits each sign across two pages on iOS.
window.print = () => {
  const images = [...document.querySelectorAll('#printSigns img')].map(img => img.src.split(',')[1]);
  post({ type: 'print', images });
  window.dispatchEvent(new Event('afterprint'));
};

// ---------- Touch layout ----------
const style = document.createElement('style');
style.textContent = `
  :root { -webkit-text-size-adjust: 100%; color-scheme: dark; }
  :root body { -webkit-tap-highlight-color: transparent; }
  /* iOS zooms the page when a field with text under 16px gets focus. */
  :root input, :root select, :root textarea, :root .form input, :root .form select, :root .form textarea { font-size: 16px; }`;
document.documentElement.appendChild(style);

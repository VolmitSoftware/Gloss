// Measures the editor on a server with many documents: from Pair until all of
// them are in the library, opening one, a change that somebody else makes,
// typing, Publish, and what goes over the line while nobody does anything.
//   node tool/scale.cjs
// DOCUMENTS is how many there are (1000), half of them menus, WIDTH how wide
// the page is (1600, and 390 is a phone), IDLE how many seconds nothing
// happens (20). The times are of this computer and only compare with others
// of it; what fails are a lost document, a choice that nobody has to make, a
// change that takes over a second to show, and a page that talks while it
// rests.
const fs = require('fs');
const path = require('path');
const {open} = require('./page.cjs');
const {fault, finish, quiet, until} = require('./look.cjs');
const {button, field, named} = require('./hand.cjs');
const {glossServer} = require('./gloss.cjs');
const {settles} = require('./stored.cjs');

const count = Math.max(2, Math.floor(Number(process.env.DOCUMENTS || 1000) / 2));
const width = Number(process.env.WIDTH || 1600);
const idle = Number(process.env.IDLE || 20) * 1000;
const fixture = name => JSON.parse(fs.readFileSync(path.resolve(__dirname, '../app/test/demo/fixtures', `${name}.json`), 'utf8'));
const hologram = fixture('hologram'), menu = fixture('menu-shop');
const many = (name, json) => Object.fromEntries(Array.from({length: count}, (_, index) => [`${name}-${String(index + 1).padStart(4, '0')}`, json]));

const says = (page, where, words) => until(page, where, words => document.querySelector('footer').innerText.includes(words), words);
const told = {};
const median = times => times.sort((a, b) => a - b)[Math.floor(times.length / 2)];
const tell = (what, ms) => { told[what] = `${Math.round(ms)} ms`; };

// Finds `words` in the library, which is a drawer on a phone.
async function find(page, words) {
  const search = named(page, 'searchbox', 'Search library');
  if (!await search.isVisible()) await button(page, 'Show library').click();
  await search.fill(words);
}

// From the press until the second picture that shows `wanted` in the page.
const opening = (row, wanted) => row.evaluate((element, wanted) => new Promise(done => {
  const begun = performance.now();
  element.click();
  const look = () => {
    if (document.querySelector('main')?.innerText.includes(wanted)) requestAnimationFrame(() => done(performance.now() - begun));
    else if (performance.now() - begun > 15000) done(NaN);
    else requestAnimationFrame(look);
  };
  requestAnimationFrame(look);
}), wanted);

async function openOne(page, kind, name) {
  await find(page, name);
  await button(page, name).waitFor();
  const ms = await opening(button(page, name), name);
  tell(`opens a ${kind}`, ms);
  if (Number.isNaN(ms)) fault(name, 'does not open');
}

// From a key until the second picture after it.
async function typing(page, text) {
  await page.evaluate(() => {
    window.keyTimes = [];
    addEventListener('keydown', () => {
      const begun = performance.now();
      requestAnimationFrame(() => requestAnimationFrame(() => window.keyTimes.push(performance.now() - begun)));
    }, true);
  });
  for (const key of text) {
    await page.keyboard.type(key);
    await page.waitForTimeout(150);
  }
  const times = await page.evaluate(() => window.keyTimes);
  tell('a key, median', median(times));
  tell('a key, slowest', Math.max(...times));
}

(async () => {
  const server = glossServer({hologram: many('sign', hologram), menu: many('shop', menu)});
  let talks = 0;
  const {browser, page, problems} = await open({
    hosted: true, at: '/#/pair', width, height: 1000, coarse: width <= 390, storage: {'gloss.mode': 'advanced'}, socket: server.socket,
    api: (url, request) => {
      const answer = server.api(url, request);
      if (answer) talks++;
      return answer;
    },
  });
  page.setDefaultTimeout(30000);
  try {
    await field(page, 'Pairing link').fill(server.code);
    await until(page, 'reads the link', () => document.body.innerText.includes('Twin Peaks'));
    await page.evaluate(() => new MutationObserver(() => {
      window.choices ||= /needs? a choice/i.test(document.body.textContent);
    }).observe(document.body, {childList: true, characterData: true, subtree: true}));
    let begun = performance.now();
    await button(page, 'Pair').click();
    await page.waitForURL(/\/server\//);
    await says(page, 'connects', 'Online');
    tell(`Pair until ${count * 2} documents are here`, performance.now() - begun);
    if (await page.evaluate(() => window.choices)) fault('pairing', 'asks for a choice');
    for (const [words, kind] of [['sign-', 'Holograms'], ['shop-', 'Menus']]) {
      await find(page, words);
      await until(page, `lists ${count} ${kind}`, wanted => [...document.querySelectorAll('button')]
        .some(row => row.innerText.replace(/\s+/g, ' ').endsWith(wanted)), `${kind} ${count}`);
    }

    await openOne(page, 'hologram', 'sign-0002');
    const waits = [];
    for (const words of ['Somebody else', 'And again', 'The last one']) {
      begun = performance.now();
      server.edit('hologram', 'sign-0002', {...hologram, lines: [`&6${words}`, ...hologram.lines.slice(1)]});
      await until(page, `shows "${words}"`, words => document.querySelector('main').parentElement.innerText.includes(words), words);
      waits.push(performance.now() - begun);
    }
    const seen = median(waits);
    tell('a change of somebody else', seen);
    if (seen > 1000) fault('a change of somebody else', `took ${Math.round(seen)} ms`);

    await openOne(page, 'menu', 'shop-0002');
    await page.getByRole('tab', {name: /^Properties/}).first().click();
    const distance = field(page, 'Offset X');
    await distance.click();
    await page.keyboard.press('ControlOrMeta+a');
    await typing(page, '12.5');
    await page.keyboard.press('Tab');
    const publish = page.getByRole('button', {name: /^Publish,? ?1$/}).first();
    await publish.waitFor();
    begun = performance.now();
    await publish.click();
    await settles(page, 'Publish', async () => server.json('menu', 'shop-0002').offset[0], now => now === 12.5, now => `the server has ${now}`);
    tell('Publish until the server has it', performance.now() - begun);

    await page.waitForTimeout(3000);
    const before = talks;
    await page.waitForTimeout(idle);
    told[`messages in ${idle / 1000} s of rest`] = talks - before;
    if (talks > before) fault('rest', `${talks - before} messages`);
    const {memory, nodes} = await page.evaluate(() => ({memory: performance.memory?.usedJSHeapSize ?? 0, nodes: document.getElementsByTagName('*').length}));
    told.memory = `${Math.round(memory / 1e6)} MB`;
    told.elements = nodes;
  } catch (error) {
    fault('scale', String(error).split('\n').slice(0, 4).join(' '));
  } finally {
    quiet(problems, 'scale');
    await browser.close();
  }
  for (const [what, value] of Object.entries(told)) console.log(`${what}: ${value}`);
  finish('scale');
})();

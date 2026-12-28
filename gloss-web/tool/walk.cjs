// Goes through the whole editor: every kind in every tab at 1600, 768 and
// 390 px in dark and light, every menu and every dialog, and the way from a
// pairing link to a published document. From the web and from disk.
//   node tool/walk.cjs                      everything
//   node tool/walk.cjs screens dialogs      only these parts
//   node tool/walk.cjs --short              from the web only, one theme for
//                                           each width and every menu at the
//                                           first width that has it, for the
//                                           workflow
// PICTURES names a folder that gets a picture of every place.
const fs = require('fs');
const path = require('path');
const {open} = require('./page.cjs');
const {contrast, fault, finish, look, quiet, until} = require('./look.cjs');
const {button, field, type, unfold} = require('./hand.cjs');
const {glossServer} = require('./gloss.cjs');
const {settles, stored} = require('./stored.cjs');

const {address, documents, names, storage} = stored(require('./documents/all.cjs'));
const pictures = process.env.PICTURES;
if (pictures) fs.mkdirSync(pictures, {recursive: true});

const short = process.argv.includes('--short');
const sizes = [{width: 1600, height: 1000}, {width: 768, height: 1024}, {width: 390, height: 844, coarse: true}];
const themes = width => !short ? ['light', 'dark'] : width === 768 ? ['light'] : ['dark'];

// What holds for a place, in its themes.
async function place(page, where) {
  for (const colorScheme of themes(page.viewportSize().width)) {
    await page.emulateMedia({colorScheme});
    // What fades or slides has to begin and to arrive before a picture.
    await page.waitForTimeout(100);
    await page.evaluate(() => Promise.allSettled(document.getAnimations()
      .filter(one => one.effect.getComputedTiming().endTime < 2000).map(one => one.finished)));
    await contrast(page, `${where}, ${colorScheme}`);
    if (pictures) await page.screenshot({animations: 'disabled', path: path.join(pictures, `${where} ${colorScheme}.png`.replace(/[^\w.-]+/g, '-'))});
  }
  await look(page, where);
}

async function visit(where, options, work) {
  const {browser, context, page, problems} = await open(options);
  page.setDefaultTimeout(30000);
  try {
    if (await until(page, where, () => document.querySelector('footer, main') !== null)) await work(page, context);
  } catch (error) {
    fault(where, String(error).split('\n').slice(0, 4).join(' '));
  } finally {
    quiet(problems, where, options.expected);
    await browser.close();
  }
}

async function go(page, name) {
  await page.evaluate(at => { location.hash = at; }, address(name));
  const title = documents[name][2] ?? name;
  await until(page, `opens ${name}`, title => document.querySelector('main')?.textContent.toLowerCase().includes(title.toLowerCase()), title);
  await page.waitForTimeout(250);
}

const tabs = page => page.locator('main [role=tab]');
const nameOf = locator => locator.evaluate(one => one.getAttribute('aria-label') || one.textContent.trim());

// Every kind in every tab.
async function screens(hosted) {
  for (const size of hosted ? sizes : sizes.slice(0, 1)) {
    const where = `${size.width}${hosted ? '' : ' disk'}`;
    await visit(where, {hosted, at: (hosted ? '/#' : '') + address(names[0]), ...size, storage: storage()}, async page => {
      for (const name of names) {
        await go(page, name);
        for (let index = 0; index < await tabs(page).count(); index++) {
          const tab = tabs(page).nth(index);
          if (!await tab.isVisible()) continue;
          await tab.click();
          await page.waitForTimeout(250);
          await place(page, `${where} ${documents[name][0]} ${name} ${index + 1} ${(await nameOf(tab)).split(' ')[0]}`);
        }
        await tabs(page).first().click();
      }
    });
  }
}

// A stage fits its frame, shows something and rests while nothing moves.
async function stages() {
  await visit('stages', {hosted: true, at: `/#${address(names[0])}`, ...sizes[0], reducedMotion: 'reduce', storage: storage()}, async page => {
    for (const name of names) {
      await go(page, name);
      if (await nameOf(tabs(page).first()) !== 'Design') continue;
      await tabs(page).first().click();
      await page.waitForTimeout(600);
      const seen = await page.evaluate(async () => {
        const stage = document.querySelector('#stage'), frame = stage.getBoundingClientRect();
        const real = window.requestAnimationFrame;
        let frames = 0;
        window.requestAnimationFrame = done => real(time => { frames++; done(time); });
        await new Promise(done => setTimeout(done, 700));
        window.requestAnimationFrame = real;
        const drawn = [...stage.querySelectorAll('canvas, img, svg, span')].some(one => {
          const box = one.getBoundingClientRect();
          return box.width > 4 && box.height > 4;
        });
        return {frames, drawn, wide: stage.scrollWidth - stage.clientWidth, high: stage.scrollHeight - stage.clientHeight, height: frame.height};
      });
      if (!seen.drawn || seen.height < 100) fault(`stage of ${name}`, 'shows nothing');
      if (seen.wide > 1 || seen.high > 1) fault(`stage of ${name}`, `is ${seen.wide} px wider and ${seen.high} px higher than its frame`);
      if (seen.frames > 3) fault(`stage of ${name}`, `draws ${seen.frames} frames while it rests`);
    }
  });
}

const above = () => document.querySelector('[role=menu], [role=listbox], [role=dialog], dialog[open]') !== null;

// Every control that opens something, once for each name and width.
async function menus() {
  const done = new Set();
  for (const size of sizes) {
    if (!short) done.clear();
    await visit(`menus ${size.width}`, {hosted: true, at: `/#${address(names[0])}`, ...size, storage: storage()}, async page => {
      for (const name of names) {
        await go(page, name);
        for (let index = 0; index < await tabs(page).count(); index++) {
          if (!await tabs(page).nth(index).isVisible()) continue;
          await tabs(page).nth(index).click();
          await unfold(page);
          await page.waitForTimeout(150);
          const all = page.locator('[aria-haspopup]:visible:not(:disabled):not([aria-disabled=true]):not([inert] *)');
          for (;;) {
            // All colors have the same picker, whatever they are for.
            const there = await all.evaluateAll(each => each.map(one => {
              const label = (one.getAttribute('aria-label') || one.textContent.trim()).replace(/[\d#].*$/, '').trim();
              return {label, key: `${one.getAttribute('aria-haspopup')} ${label.replace(/^.*: (?=Choose a color$)/, '')}`};
            }));
            const at = there.findIndex(({key}) => !done.has(key));
            if (at < 0) break;
            const one = all.nth(at), {label, key} = there[at];
            done.add(key);
            const where = `${size.width} ${name}, ${label || 'a control without a name'}`;
            await one.click();
            // A field without anything to choose has no list.
            if (await one.evaluate(one => one.matches('input')) && !await page.evaluate(above)) continue;
            if (!await until(page, `${where} opens`, above)) continue;
            await page.waitForTimeout(150);
            await place(page, `menu ${where}`);
            await page.keyboard.press('Escape');
            await until(page, `${where} closes with Escape`, () => document.querySelector('[role=menu], [role=listbox], [role=dialog], dialog[open]') === null);
          }
        }
        await tabs(page).first().click();
      }
    });
  }
}

const dialog = page => page.locator('dialog[open]').last();
const opened = (page, where) => until(page, `${where} opens`, () => document.querySelector('dialog[open]') !== null);
const closed = (page, where) => until(page, `${where} closes`, () => document.querySelector('dialog[open]') === null);

async function run(page, words) {
  await page.keyboard.press('ControlOrMeta+k');
  await opened(page, 'Search');
  await page.keyboard.type(words);
  await page.waitForTimeout(250);
  await page.keyboard.press('Enter');
  await page.waitForTimeout(400);
}

// What a dialog shows after something was done in it.
const further = {
  Import: page => dialog(page).getByRole('textbox').first().fill(JSON.stringify(documents.warps[1])),
  'Erase all local data': page => dialog(page).getByRole('button', {name: 'Erase all local data'}).click(),
};

// Every dialog, and every page that a dialog has.
async function dialogs(hosted) {
  for (const size of hosted ? sizes : sizes.slice(0, 1)) {
    const at = `${size.width}${hosted ? '' : ' disk'}`;
    await visit(`dialogs ${at}`, {hosted, at: (hosted ? '/#' : '') + address('hub'), ...size, storage: storage('hub')}, async page => {
      await page.waitForTimeout(400);
      for (const words of [
        'New document', 'Import', 'Export workspace bundle', 'Images', 'Move to folder', 'Change runtime id', 'Settings', 'Help', 'Keyboard shortcuts',
        'Erase all local data',
      ]) {
        const where = `${at} dialog ${words}`;
        await run(page, words);
        if (!await opened(page, where)) continue;
        await place(page, where);
        const pages = dialog(page).locator('[role=tab], nav button');
        for (let index = 0; index < await pages.count(); index++) {
          if (!await pages.nth(index).isVisible()) continue;
          const name = await nameOf(pages.nth(index));
          await pages.nth(index).click();
          await page.waitForTimeout(200);
          await place(page, `${where}, ${index + 1} ${name}`);
        }
        if (further[words]) {
          await further[words](page);
          await page.waitForTimeout(500);
          await place(page, `${where}, further`);
        }
        for (let left = 3; left > 0 && await dialog(page).count(); left--) {
          await page.keyboard.press('Escape');
          await page.waitForTimeout(250);
        }
        await closed(page, where);
      }
      await page.keyboard.press('ControlOrMeta+k');
      await opened(page, 'Search');
      await place(page, `${at} dialog Search`);
      await page.keyboard.press('Escape');
      await page.keyboard.press('j');
      await page.waitForTimeout(300);
      await place(page, `${at} Problems`);
    });
  }
}

// The first visit: Start, the tour and the page that pairs.
async function starts(hosted) {
  for (const size of hosted ? sizes : sizes.slice(0, 1)) {
    const at = `${size.width}${hosted ? '' : ' disk'}`;
    await visit(`Start ${at}`, {hosted, at: hosted ? '/#/' : '/', ...size}, async page => {
      await page.waitForTimeout(400);
      await place(page, `${at} Start`);
      await page.evaluate(() => { location.hash = '/pair'; });
      await page.waitForTimeout(400);
      await place(page, `${at} Pair`);
    });
    await visit(`tour ${at}`, {hosted, at: hosted ? '/#/workspace' : '/workspace', ...size, tour: true}, async page => {
      for (let step = 1; step <= 7; step++) {
        if (!await until(page, `${at} tour, step ${step}`, step => document.body.innerText.includes(`Step ${step} of 7`), step)) return;
        await page.waitForTimeout(200);
        await place(page, `${at} tour ${step}`);
        await page.keyboard.press('Enter');
      }
    });
  }
}

// From a link to a published document, with somebody else who edits as well,
// and to the end of the pairing: over the relay, directly, and with both.
// Only from the web: a page from disk cannot reach a server.
async function servers() {
  for (const [index, size] of sizes.entries()) {
    const at = `${size.width}`;
    const marker = {schemaVersion: 1, revision: 4, anchor: {world: 'world', x: 0, y: 64, z: 0}, label: 'Diner', color: '#FFAA00'};
    const server = glossServer({
      marker: {diner: marker, sawmill: {...marker, label: 'Sawmill'}}, menu: {warps: documents.warps[1]}, scoreboard: {lobby: documents.scoreboard[1]},
    });
    const label = wanted => settles(page, at, async () => server.json('marker', 'diner').label, now => now === wanted, now => `the server has "${now}" instead of "${wanted}"`);
    let page;
    await visit(`server ${at}`, {
      hosted: true, at: '/#/pair', ...size, api: server.api, socket: server.socket,
      // The browser itself says that a server does not answer.
      expected: /GPU stall|Failed to load resource|WebSocket/,
    }, async one => {
      page = one;
      const says = (what, words) => until(page, `${at} ${what}`, words => document.body.innerText.includes(words), words);
      const ways = {relay: index !== 1, direct: index !== 0};
      await field(page, 'Pairing link').fill(server.link({
        ...ways, scopes: ['read', 'history', 'publish:screens', 'publish:world'], folders: ['shop', 'events'], label: 'Builders', minutes: -1,
      }));
      await says('reads the link', 'Pair Twin Peaks');
      await unfold(page);
      await place(page, `${at} server pairing`);
      await button(page, 'Pair').click();
      await says('says that the link is over', 'This link expired.');
      await place(page, `${at} server expired`);
      await page.reload();
      await field(page, 'Pairing link').fill(server.link(ways));
      await button(page, 'Pair').click();
      if (!await until(page, `${at} is paired`, () => location.hash.includes('/server/'))) return;

      // On a phone the library slides away after a publish, so a tab that is
      // still seen may be gone before the press.
      const side = async (tab, row, tries = 3) => {
        const name = page.getByRole('tab', {name: new RegExp(`^${tab}`)}).first();
        const show = button(page, 'Show library');
        // A page that was just paired has neither of them yet.
        await name.or(show).first().waitFor();
        try {
          if (!await name.isVisible()) await show.click({timeout: 5000});
          await name.click({timeout: 5000});
          await page.waitForTimeout(300);
          if (row) await button(page, row).click({timeout: 5000});
        } catch (error) {
          if (tries === 1) throw error;
          return side(tab, row, tries - 1);
        }
        await page.waitForTimeout(400);
      };
      const write = async words => {
        await tabs(page).getByText('Properties', {exact: true}).first().click();
        await type(page, 'Label', words);
      };
      const publish = () => page.getByRole('button', {name: /^Publish/}).first().click();

      await side('Library', 'diner');
      await write('Diner, open');
      await place(page, `${at} server changed`);
      await publish();
      await label('Diner, open');
      await says('published', 'Published');

      // Both sides change the same document.
      await write('Diner, mine');
      server.edit('marker', 'diner', {...marker, label: 'Diner, theirs'});
      await page.waitForTimeout(600);
      await side('Changes');
      await says('asks', 'Needs a choice');
      await place(page, `${at} server choice`);
      await button(page, 'Keep mine, diner').click();
      await page.waitForTimeout(500);
      await page.keyboard.press('Escape');
      await publish();
      await label('Diner, mine');

      // What nobody touched here follows the server.
      await side('Library', 'sawmill');
      server.edit('marker', 'sawmill', {...marker, label: 'Old sawmill'});
      await tabs(page).getByText('Properties', {exact: true}).first().click();
      await until(page, `${at} follows the server`, () => [...document.querySelectorAll('main input, main textarea')].some(one => one.value === 'Old sawmill'));

      await side('Library', 'diner');
      await run(page, 'Server versions');
      if (await opened(page, `${at} Versions`)) {
        await dialog(page).getByRole('option').or(dialog(page).getByRole('radio')).or(dialog(page).getByRole('button', {name: /editor/})).first().click();
        await page.waitForTimeout(400);
        await place(page, `${at} server versions`);
      }
      await page.keyboard.press('Escape');
      await closed(page, `${at} Versions`);
      await run(page, 'Settings');
      if (await opened(page, `${at} Settings`)) {
        await place(page, `${at} server settings`);
        await dialog(page).getByRole('button', {name: 'Forget server'}).click();
        await says('forgets', 'Forgot Twin Peaks');
        await place(page, `${at} server forgotten`);
        await button(page, 'Undo').click();
        await until(page, `${at} has the server again`, () => location.hash.includes('/server/'));
      }
      await closed(page, `${at} Settings`);
      const online = () => /Online/.test(document.querySelector('footer').innerText);
      await until(page, `${at} is online again`, online);

      server.leave();
      await until(page, `${at} says that the server is gone`, () => !/Online/.test(document.querySelector('footer').innerText));
      await page.waitForTimeout(1200);
      await place(page, `${at} server gone`);
      server.leave(false);
      await until(page, `${at} comes back`, online);

      server.end('token-expired');
      await says('says that the pairing ended', 'The pairing with Twin Peaks ended.');
      await place(page, `${at} server ended`);
      await page.evaluate(() => { location.hash = '/'; });
      await page.waitForTimeout(500);
      await place(page, `${at} server start`);
      await page.goBack();
      await button(page, 'Pair again').click();
      await says('asks for a link', 'Run on the server');
      await place(page, `${at} server pair again`);
      await field(page, 'Pairing link').fill(server.link({relay: true}));
      await button(page, 'Pair').click();
      await until(page, `${at} is paired again`, () => location.hash.includes('/server/'));
      await until(page, `${at} is online after pairing again`, online);

      // What was forgotten ends on the server when the page goes, or with the
      // next one.
      await run(page, 'Settings');
      await dialog(page).getByRole('button', {name: 'Forget server'}).click();
      await says('forgets for good', 'Forgot Twin Peaks');
      await page.reload();
      await settles(page, at, async () => [...server.tokens.values()].filter(one => !one.over).length, now => now === 0, now => `${now} pairings of a forgotten server still work`);
    });
  }
}

(async () => {
  const parts = {screens, stages, menus, dialogs, starts, servers};
  const wanted = process.argv.slice(2).filter(word => word !== '--short');
  for (const name of wanted.length ? wanted : Object.keys(parts)) {
    const start = Date.now();
    await parts[name](true);
    if (!short && ['screens', 'dialogs', 'starts'].includes(name)) await parts[name](false);
    console.log(`${name}: ${Math.round((Date.now() - start) / 1000)} s`);
  }
  finish('walk');
})();

// What stands on the screen of the game: sidebar, tab list, boss bar, server
// list entry, chat and bubbles, each changed the way a person does it and read
// back from the file and from the stage. With a mouse from the web and from
// disk; every kind once with a finger and once in Hebrew.
const zlib = require('zlib');
const {open} = require('../page.cjs');
const {fault, finish, look, quiet, until} = require('../look.cjs');
const {button, each, named, type, undo} = require('../hand.cjs');
const {picture, point, press, repaints, returns} = require('../stage.cjs');
const {at, settles, stored, text} = require('../stored.cjs');

const {documents, file, holds, storage} = stored(require('../documents/hud.cjs'));

const stage = page => page.evaluate(() => document.querySelector('#stage')?.textContent);
const shows = (page, where, ...words) => settles(page, where, () => stage(page), now => words.every(one => now.includes(one)),
  now => `the stage lacks ${words.filter(one => !now?.includes(one)).map(text).join(', ')}`);
const hides = (page, where, ...words) => settles(page, where, () => stage(page), now => !words.some(one => now.includes(one)),
  now => `the stage still has ${words.filter(one => now?.includes(one)).map(text).join(', ')}`);

// Of some kinds there is one file, which the library calls by its kind.
const single = {motd: 'MOTD', tablist: 'Tab list'};

async function goTo(page, name) {
  await named(page, 'tab', 'Library').click();
  await button(page, single[name] ?? name).click();
  await named(page, 'tab', 'Contents').click();
  await page.waitForTimeout(600);
}

// Opens a part from Contents, where its name begins the button.
async function part(page, name, nth = 0) {
  await page.getByRole('navigation').getByRole('button', {name: new RegExp(`^${name}`)}).nth(nth).click();
  await page.waitForTimeout(250);
}

async function group(page, name) {
  const heading = page.getByRole('complementary').getByRole('button', {name: new RegExp(`^${name}( |$)`)}).first();
  if (await heading.getAttribute('aria-expanded') !== 'true') await heading.click();
}

// A choice is a row of buttons or, with many options, a menu.
async function choose(page, name, option) {
  const buttons = page.getByRole('radiogroup', {name, exact: true}).first();
  if (await buttons.count()) return buttons.getByRole('radio', {name: option, exact: true}).click();
  await named(page, 'combobox', name).click();
  await named(page, 'option', option).click();
}

// The picture of a switch lies over it, so it is pressed with a key.
async function turn(page, name) {
  await named(page, 'switch', name).focus();
  await page.keyboard.press('Space');
}

async function closes(page, where) {
  await page.keyboard.press('Escape');
  await until(page, `${where}: Escape closes it`, () => document.querySelector('[role=dialog]') === null);
}

async function scoreboard(page, where) {
  await goTo(page, 'scoreboard');
  await part(page, 'stats');
  await shows(page, `${where} section`, 'Kills', 'Deaths');
  await button(page, 'Add line').click();
  await type(page, 'Line 4', '&7Bounty: &f40');
  await holds(page, where, 'scoreboard', 'presentation/layout/sections/stats/3', '&7Bounty: &f40');
  await shows(page, `${where} section`, 'Bounty: 40');
  await look(page, `${where} section`);

  await part(page, 'overview');
  await shows(page, `${where} page`, 'Welcome', 'Bounty: 40', 'map.example.net');
  await type(page, 'Duration', '80');
  await holds(page, where, 'scoreboard', 'presentation/layout/pages/0/durationTicks', 80);
  await part(page, 'market');
  await shows(page, `${where} page`, 'Market', 'Stalls open', 'map.example.net');
  await look(page, `${where} page`);

  await part(page, 'Default');
  await group(page, 'Rotation and refresh');
  await choose(page, 'Overflow', 'Reject overflow');
  await holds(page, where, 'scoreboard', 'presentation/layout/overflow', 'error');
  await choose(page, 'Overflow', 'Truncate');
  await named(page, 'checkbox', 'Text interval, automatic').click();
  await type(page, 'Text interval', '15');
  await holds(page, where, 'scoreboard', 'presentation/layout/refresh/textTicks', 15);
  await named(page, 'checkbox', 'Text interval, automatic').click();
  await holds(page, where, 'scoreboard', 'presentation/layout/refresh/textTicks', undefined);
  await look(page, `${where} look`);

  // A look brings pages of its own and leaves those of the board alone.
  const pages = at(await file(page, 'scoreboard'), 'presentation/layout/pages');
  await part(page, 'nether');
  await shows(page, `${where} other look`, 'Stay close to the portal');
  await group(page, 'Rotation and refresh');
  await choose(page, 'Overflow', 'Reject overflow');
  await holds(page, where, 'scoreboard', 'variants/0/presentation/layout/overflow', 'error');
  await holds(page, where, 'scoreboard', 'presentation/layout/pages', pages);
  await undo(page);
  await holds(page, where, 'scoreboard', 'variants/0', documents.scoreboard[1].variants[0]);

  await part(page, 'Below name');
  await turn(page, 'Enabled');
  await type(page, 'Title', '&cHealth');
  await type(page, 'Numeric value', 'viewer.health');
  await choose(page, 'Slot conflict', 'Override');
  await holds(page, where, 'scoreboard', 'objectives/belowName/title', '&cHealth');
  await holds(page, where, 'scoreboard', 'objectives/belowName/conflict', 'override');
  await look(page, `${where} objective`);
}

async function surface(page, where) {
  await goTo(page, 'surface');
  await shows(page, where, 'Dragon raid');
  await look(page, where);
  await type(page, 'Bossbar group', 'events');
  await holds(page, where, 'surface', 'group', 'events');
  await group(page, 'Delivery');
  await choose(page, 'Busy-slot behavior', 'Drop');
  await holds(page, where, 'surface', 'delivery/mode', 'drop');
  await choose(page, 'Deduplication', 'Same content');
  await holds(page, where, 'surface', 'delivery/deduplicate', 'content');
  await look(page, `${where} delivery`);

  await part(page, 'Default');
  await group(page, 'Boss bar');
  await button(page, 'Create fog').or(named(page, 'checkbox', 'Create fog')).first().click();
  await holds(page, where, 'surface', 'presentation/flags', ['darken_sky', 'create_fog']);
  await type(page, 'Progress', '0.25');
  await shows(page, `${where} progress`, 'Progress 25%');
  await look(page, `${where} look`);

  // The first event has a period that no other event has, and the second one a
  // key that Gloss does not know.
  await part(page, 'Interval');
  await choose(page, 'Event', 'Join');
  await holds(page, where, 'surface', 'on/0', {trigger: 'join', when: 'viewer.level > 3'});
  await choose(page, 'Event', 'Interval');
  await type(page, 'Interval', '200');
  await holds(page, where, 'surface', 'on/0', {trigger: 'interval', everyTicks: 200, when: 'viewer.level > 3'});
  await look(page, `${where} event`);
  await part(page, 'World change');
  await choose(page, 'Event', 'Server change');
  await holds(page, where, 'surface', 'on/1', {trigger: 'server_change', worlds: ['world_nether']});
}

// A picture of [size] times [size] in one color.
function png(size) {
  const chunk = (name, data) => {
    const body = Buffer.concat([Buffer.from(name), data]), head = Buffer.alloc(4), sum = Buffer.alloc(4);
    head.writeUInt32BE(data.length);
    sum.writeUInt32BE(zlib.crc32(body));
    return Buffer.concat([head, body, sum]);
  };
  const header = Buffer.alloc(13);
  header.writeUInt32BE(size, 0);
  header.writeUInt32BE(size, 4);
  header.set([8, 2, 0, 0, 0], 8);
  const row = Buffer.concat([Buffer.from([0]), Buffer.alloc(size * 3, 0x9a)]);
  return Buffer.concat([
    Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', header),
    chunk('IDAT', zlib.deflateSync(Buffer.concat(Array(size).fill(row)))), chunk('IEND', Buffer.alloc(0)),
  ]);
}

async function motd(page, where) {
  await goTo(page, 'motd');
  await shows(page, where, 'Twin Peaks survival', '42/100');
  await look(page, where);
  const without = await picture(page);
  const [chooser] = await Promise.all([page.waitForEvent('filechooser'), page.getByRole('button', {name: /^Upload/}).first().click()]);
  await chooser.setFiles({name: 'crest.png', mimeType: 'image/png', buffer: png(64)});
  await settles(page, where, () => file(page, 'motd'), now => /crest\.png$/.test(now.favicon), now => `the server icon is ${text(now.favicon)}`);
  await repaints(page, `${where} icon`, without);

  await part(page, 'Entry 1');
  await group(page, 'Hover sample');
  const before = await picture(page);
  await point(page, page.locator('#stage').getByRole('button', {name: /^42\/100/}).first());
  await repaints(page, `${where} hover sample`, before);
  await look(page, `${where} entry`);
  await group(page, 'Counts');
  await type(page, 'Online count', '77');
  await shows(page, `${where} counts`, '77/100');

  await button(page, 'Sample').click();
  await turn(page, 'Simulate request selection');
  await shows(page, `${where} request`, 'Selected entry 1; eligible responses: 1.', 'Website: https://example.net', 'Map: https://map.example.net', 'Support: ');
  await type(page, 'Requested hostname', 'event.example.net');
  await shows(page, `${where} request`, 'eligible responses: 2.');
  await look(page, `${where} request`);
  await turn(page, 'Simulate request selection');
  await closes(page, where);

  await page.getByRole('button', {name: 'Add server link', exact: true}).click();
  await type(page, 'Address', 'https://example.net/news');
  await choose(page, 'Type', 'News');
  await holds(page, where, 'motd', 'links/3', {type: 'news', url: 'https://example.net/news'});
}

async function tablist(page, where) {
  await goTo(page, 'tablist');
  await shows(page, where, 'Season 4', 'Guards', 'and 15 more');
  await look(page, where);
  await press(page, page.locator('#stage').getByRole('button', {name: 'Season 4, Fixed cell 2', exact: true}));
  await type(page, 'Text', '&7Season 5');
  await holds(page, where, 'tablist', 'layout/slots/1/text', '&7Season 5');
  await shows(page, `${where} cell`, 'Season 5');
  await choose(page, 'Skin', 'gold');
  await holds(page, where, 'tablist', 'layout/slots/1/skin', 'gold');
  await look(page, `${where} cell`);

  await part(page, 'players');
  await group(page, 'Sort');
  await look(page, `${where} section`);
  await group(page, 'Overflow');
  await type(page, 'Overflow text', '&8{count} others');
  await holds(page, where, 'tablist', 'layout/sections/0/overflowFormat', '&8{count} others');
  await shows(page, `${where} section`, '15 others');
  const first = () => page.evaluate(() => /^(.*), Section players$/.exec(
    [...document.querySelectorAll('#stage button')].map(one => one.getAttribute('aria-label')).find(name => / Section players$/.test(name ?? '')))?.[1]);
  const before = await first();
  await page.getByRole('complementary').getByRole('button', {name: /^1\./}).first().click();
  await choose(page, 'Direction', 'Descending');
  await settles(page, where, first, now => now !== before, now => `the list still begins with ${now}`);
  await holds(page, where, 'tablist', 'layout/sections/0/sort/0/direction', 'descending');

  // A layout for a world of its own, on top of the cells of the first one.
  await page.getByRole('button', {name: 'Add look', exact: true}).last().click();
  await type(page, 'Condition', "viewer.world == 'world_the_end'");
  await settles(page, where, () => file(page, 'tablist'), now => now.layout.variants[0]?.when === "viewer.world == 'world_the_end'"
    && now.layout.variants[0].presentation.slots.length === 3, now => `the new layout is ${text(now.layout.variants)?.slice(0, 200)}`);
  await look(page, `${where} other layout`);
}

async function channel(page, where) {
  await goTo(page, 'channel');
  await shows(page, where, 'old build');
  await hides(page, where, 'new build');
  await look(page, where);
  await page.locator('#stage-chat').fill('a badword and a new build');
  await page.locator('#stage-chat').press('Enter');
  await shows(page, `${where} said`, 'a *** and a old build');
  await look(page, `${where} said`);

  // The second filter gets what the first one left.
  await group(page, 'Message filters');
  await page.getByRole('complementary').getByRole('button', {name: /^1\./}).first().click();
  await type(page, 'Literal replacement', 'new build');
  await holds(page, where, 'channel', 'filters/0/replace', 'new build');
  await shows(page, `${where} order`, 'a old build and a old build');
  await type(page, 'RE2 pattern', '(');
  await settles(page, where, () => page.evaluate(() => /No problems/.test(document.querySelector('footer').textContent)), quietly => !quietly,
    () => 'a pattern that cannot be read is no problem');
  await undo(page);
  await look(page, `${where} filters`);

  await group(page, 'Filter policy');
  await type(page, 'Maximum input characters', '10');
  await holds(page, where, 'channel', 'filtering/maxInputCharacters', 10);
  await hides(page, `${where} limit`, 'a old build and a old build');
  await look(page, `${where} limit`);

  // The look has a limit of its own, so the message passes there.
  await part(page, 'staff');
  await group(page, 'Filter policy');
  await look(page, `${where} look`);
  await page.getByRole('switch', {name: 'Same as the channel, Filter policy'}).focus();
  await page.keyboard.press('Space');
  await type(page, 'Maximum input characters', '400');
  await settles(page, where, () => file(page, 'channel'), now => JSON.stringify(now.variants[0]).includes('"maxInputCharacters":400'),
    now => `the look is ${text(now.variants[0])}`);
  await shows(page, `${where} own limit`, 'a old build and a old build');
}

async function bubbleStyle(page, where) {
  await goTo(page, 'bubbleStyle');
  await look(page, where);
  await button(page, 'Pause').click();
  await page.waitForTimeout(300);
  const four = await picture(page);
  await group(page, 'Stack');
  await type(page, 'Bubbles per sender', '1');
  await holds(page, where, 'bubbleStyle', 'maxPerSender', 1);
  await repaints(page, `${where} one bubble`, four);
  await choose(page, 'Overflow', 'Reject new');
  await holds(page, where, 'bubbleStyle', 'overflow', 'reject-new');
  await group(page, 'Wrap and lifetime');
  await type(page, 'Word wrap', '16');
  await holds(page, where, 'bubbleStyle', 'wordWrapChars', 16);
  await group(page, 'Motion');
  await group(page, 'Shimmer');
  await look(page, `${where} open`);
  await undo(page, 3);
  await holds(page, where, 'bubbleStyle', 'maxPerSender', 4);
  await returns(page, `${where} four bubbles`, four);
}

// All kinds that are tried by hand, or those with the names of `some`.
async function work(where, options, some) {
  const {browser, page, problems} = await open({width: 1440, height: 900, ...options, storage: storage('scoreboard')});
  const steps = {scoreboard, surface, motd, tablist, channel, bubbleStyle};
  await each(page, where, Object.fromEntries(Object.entries(steps).filter(([name]) => !some || some.includes(name))));
  quiet(problems, where);
  await browser.close();
}

// One value of each kind that is typed on a phone: its field, what is typed,
// where it stands in the file, and what it is there.
const typed = {
  scoreboard: ['Priority', '4', 'select/priority', 4],
  surface: ['Bossbar group', 'events', 'group', 'events'],
  channel: ['Channel name', 'town', 'channel/name', 'town'],
  bubbleStyle: ['Prefix', '&e', 'prefix', '&e'],
  emoji: ['Trigger', ':heart:', 'trigger', ':heart:'],
  leaderboard: ['Rows', '5', 'size', 5],
};

const opened = () => document.querySelector('main [role=tabpanel]') !== null;

async function finger(name) {
  const where = `finger ${name}`;
  const {browser, page, problems} = await open({hosted: true, at: '/#/workspace', width: 390, height: 844, coarse: true, dark: false, storage: storage(name)});
  page.setDefaultTimeout(30000);
  try {
    if (!await until(page, where, opened)) return;
    await page.waitForTimeout(700);
    await look(page, `${where} Design`);
    await named(page, 'tab', 'Properties').click();
    await page.waitForTimeout(300);
    await look(page, `${where} Properties`);
    if (typed[name]) {
      const [label, value, path, now] = typed[name];
      await type(page, label, value);
      await holds(page, where, name, path, now);
    }
  } catch (error) {
    fault(where, String(error).split('\n').slice(0, 3).join(' '));
  } finally {
    quiet(problems, where);
    await browser.close();
  }
}

async function hebrew(name) {
  const where = `Hebrew ${name}`;
  const {browser, page, problems} = await open({hosted: true, at: '/#/workspace', width: 1440, height: 900, storage: storage(name, {'gloss.locale': 'he_IL'})});
  try {
    if (!await until(page, where, opened)) return;
    await page.waitForTimeout(700);
    await look(page, where);
    if (await page.evaluate(() => document.documentElement.dir) !== 'rtl') fault(where, 'does not read from the right');
  } catch (error) {
    fault(where, String(error).split('\n').slice(0, 3).join(' '));
  } finally {
    quiet(problems, where);
    await browser.close();
  }
}

(async () => {
  const names = Object.keys(documents);
  const some = process.argv.slice(2);
  if (some.length) {
    await work('hosted', {hosted: true, at: '/#/workspace', dark: true}, some);
    return finish('hud');
  }
  await work('hosted', {hosted: true, at: '/#/workspace', dark: true});
  await work('from disk', {hosted: false, at: '/workspace', dark: false});
  for (const name of names) await finger(name);
  for (const name of names) await hebrew(name);
  finish('hud');
})();

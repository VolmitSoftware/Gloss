// Cards of containers, the chest, the map of routes and the shared resources
// with a real pointer and real keys: what is moved, typed and taken back, and
// that the rest of a file stays as it was. With a mouse from the web and from
// disk; every screen once with a finger and once in Hebrew.
const {open} = require('../page.cjs');
const {fault, finish, look, quiet, until} = require('../look.cjs');
const {button, drag, each, field, readsLeft, type, undo} = require('../hand.cjs');
const {stored, text} = require('../stored.cjs');

const {becomes, documents, file, holds, idOf, keeps, storage} = stored(require('../documents/containers.cjs'));

const contents = page => page.getByRole('tab', {name: 'Contents', exact: true}).click();

// Goes to [name] in the library.
async function goTo(page, name) {
  await page.getByRole('tab', {name: 'Library', exact: true}).click();
  await button(page, name).click();
  await page.waitForTimeout(700);
}

const footer = page => page.evaluate(() => document.querySelector('footer').textContent);
const middle = async page => {
  const box = await page.locator('#stage [role=application]').first().boundingBox();
  return [box.x + box.width / 2, box.y + box.height / 2, Number(/(\d+)%/.exec(await footer(page))?.[1]) / 100];
};

async function card(page, where) {
  await goTo(page, 'furnace');
  await look(page, where);
  const [x, y, scale] = await middle(page);
  // The first slot lies 40 units left of the middle and 18 above it.
  const slot = [x - 40 * scale, y - 18 * scale];
  await drag(page, slot, [slot[0], slot[1] - 20 * scale]);
  const {y: place} = documents.furnace[1].elements[0];
  await becomes(page, where, 'furnace', now => now.elements[0].y - place < -5 || now.elements[0].y - place > 5,
    now => `a drag left the slot at ${now.elements[0].y}`);
  await undo(page);
  await holds(page, where, 'furnace', 'elements/0/y', documents.furnace[1].elements[0].y);
  if (await footer(page).then(line => /problem|error/.test(line) && !/No problems/.test(line))) fault(where, 'a problem after Undo');

  await page.getByRole('tab', {name: 'Simulation', exact: true}).click();
  const progress = field(page, 'Smelting progress (game ticks)');
  await progress.fill('640');
  await progress.press('Enter');
  await page.waitForTimeout(700);
  if (await progress.inputValue() !== '640') fault(where, `the pinned value runs on to ${await progress.inputValue()}`);
  await look(page, `${where} simulation`);
  await page.getByRole('button', {name: 'Unpin all'}).first().click();
  await until(page, `${where}: a released value runs`, () => [...document.querySelectorAll('input')]
    .some(input => input.id.includes('cookTime') && input.value !== '640') || ![...document.querySelectorAll('input')].some(input => input.id.includes('cookTime')));

  const before = text(await file(page, 'furnace'));
  await page.getByRole('tab', {name: 'Play', exact: true}).click();
  await page.waitForTimeout(900);
  await look(page, `${where} Play`);
  if (text(await file(page, 'furnace')) !== before) fault(where, 'Play wrote into the file');
  await page.getByRole('tab', {name: 'Design', exact: true}).click();
}

// The picture lies over what it says in words, so a press goes to the place.
async function press(page, name, options) {
  const box = await button(page, name).boundingBox();
  await page.mouse.click(box.x + box.width / 2, box.y + box.height / 2, options);
}

async function chest(page, where) {
  await goTo(page, 'chest');
  await look(page, where);
  await press(page, 'Slot 49, Close');
  if (await field(page, 'Key').inputValue() !== 'X') fault(where, 'a press on slot 49 did not open its key');
  await button(page, 'Slot 49, Close').focus();
  await page.keyboard.press('ArrowLeft');
  const reached = await page.evaluate(() => document.activeElement.getAttribute('aria-label'));
  if (!/^Slot 48/.test(reached ?? '')) fault(where, `the left arrow went to ${reached}`);

  await press(page, 'Slot 22, empty', {button: 'right'});
  await look(page, `${where} menu`);
  await page.getByRole('menuitem', {name: 'Add Button in slot 22'}).click();
  await holds(page, where, 'chest', 'slots/22/type', 'button');
  await undo(page);
  await holds(page, where, 'chest', 'slots/22', undefined);

  await contents(page);
  await button(page, 'Inventory').click();
  await page.getByRole('button', {name: /^Refresh/}).first().click();
  await look(page, `${where} refresh`);
  await type(page, 'Slots', '40');
  await holds(page, where, 'chest', 'refresh/slotsTicks', 40);
  await undo(page);
  await holds(page, where, 'chest', 'refresh', documents.chest[1].refresh);
  await keeps(page, where, 'chest', ['keys', 'slots', 'list', 'variants', 'mask']);
}

async function flow(page, where) {
  await goTo(page, 'flow');
  await look(page, where);
  await contents(page);
  // The arrow in front of the row has the same name.
  await page.locator(`[id="contents-part-menus:${idOf('warps')}"]`).click();
  const stage = page.locator('#stage [role=application]').first();
  await stage.focus();
  await page.keyboard.press('Shift+ArrowRight');
  await becomes(page, where, 'flow', now => now.positions?.[idOf('warps')],
    now => `Shift and an arrow key left the places at ${text(now.positions)}`);
  await undo(page);
  await holds(page, where, 'flow', 'positions', {});

  await button(page, 'spawn').click();
  await look(page, `${where} world panel`);
  await type(page, 'View range', '4');
  await holds(page, where, 'flow', 'runtimeBoard/visibility/viewRange', 4);
  await holds(page, where, 'flow', 'runtimeBoard/visibility/interactionRange', 4);
  await undo(page);
  await holds(page, where, 'flow', 'runtimeBoard/visibility', documents.flow[1].runtimeBoard.visibility);
  await type(page, 'World UUID', 'nowhere');
  if (!await page.getByText('That is not a UUID.').first().isVisible()) fault(where, 'a wrong UUID is taken without a word');
  await keeps(page, where, 'flow', ['runtimeBoard/uuid', 'runtimeBoard/transform', 'runtimeBoardId']);
  await field(page, 'World UUID').press('Escape');
}

async function animation(page, where) {
  await goTo(page, 'sweep');
  const caption = () => page.evaluate(() => /Frame (\d+) of 7/.exec(document.querySelector('#stage').textContent)?.[1]);
  await page.getByRole('button', {name: /^Pause/}).first().click();
  // The picture follows with the next frame of the screen.
  await page.waitForTimeout(250);
  const first = await caption();
  await page.getByRole('button', {name: /^Next frame/}).first().click();
  await page.waitForTimeout(250);
  const second = await caption();
  if (!first || !second || first === second) fault(where, `Next frame went from ${first} to ${second}`);
  await look(page, where);
  await type(page, 'Frame interval', '250');
  await holds(page, where, 'sweep', 'frameIntervalMs', 250);
  await undo(page);
  await keeps(page, where, 'sweep', ['frames', 'mode']);
  await page.getByRole('button', {name: /^Play/}).first().click();
}

async function shared(page, where) {
  await goTo(page, 'en_us');
  await look(page, `${where} strings`);
  await type(page, 'goodbye', '&7Until tomorrow');
  await holds(page, where, 'en_us', 'entries/goodbye', '&7Until tomorrow');
  await undo(page);
  await holds(page, where, 'en_us', 'entries/goodbye', documents.en_us[1].entries.goodbye);
  await keeps(page, where, 'en_us', ['entries', 'locale']);

  await goTo(page, 'icons');
  await contents(page);
  await button(page, 'gem').click();
  await look(page, `${where} glyph`);
  await type(page, 'Height', '18');
  await holds(page, where, 'icons', 'glyphs/1/height', 18);
  await button(page, 'quest').click();
  await look(page, `${where} waypoint style`);
  await type(page, 'Far distance', '90');
  await holds(page, where, 'icons', 'waypointStyles/0/farDistance', 90);
  await keeps(page, where, 'icons', ['glyphs/0', 'overlays', 'space', 'kept', 'waypointStyles/0/sprites']);
  await undo(page, 2);

  await goTo(page, 'greeting');
  await contents(page);
  await button(page, 'Chat').click();
  await look(page, `${where} trigger`);
  await button(page, 'Trigger').click().catch(() => page.getByRole('combobox', {name: 'Trigger'}).first().click());
  await page.getByRole('option', {name: 'Interval', exact: true}).or(page.getByRole('menuitemradio', {name: 'Interval', exact: true})).first().click();
  await holds(page, where, 'greeting', 'on/0/trigger', 'interval');
  await holds(page, where, 'greeting', 'on/0/pattern', undefined);
  await keeps(page, where, 'greeting', ['on/0/do', 'on/1', 'on/2', 'state', 'matching']);
  await undo(page);
  await holds(page, where, 'greeting', 'on/0', documents.greeting[1].on[0]);

  await goTo(page, 'Presets');
  await look(page, `${where} presets`);
  await button(page, 'event').click();
  await look(page, `${where} preset`);
  if (await field(page, 'Priority').inputValue() !== '5') fault(where, 'the preset does not show the default that it inherits');
  await type(page, 'Priority', '9');
  await holds(page, where, 'presets', 'presets/boards/event/values/select', {priority: 9});
  await button(page, 'Reset Priority').click();
  await holds(page, where, 'presets', 'presets/boards/event/values', documents.presets[1].presets.boards.event.values);
  await keeps(page, where, 'presets', ['defaults', 'presets/boards/base', 'presets/behaviors']);
}

async function work(where, options) {
  const {browser, page, problems} = await open({width: 1440, height: 900, ...options, storage: storage('furnace')});
  await each(page, where, {card, chest, flow, animation, shared});
  quiet(problems, where);
  await browser.close();
}

async function glance(where, names, options, more) {
  for (const name of names) {
    const {browser, page, problems} = await open({...options, storage: storage(name, more)});
    try {
      await page.waitForTimeout(1200);
      await look(page, `${where} ${name}`);
      await readsLeft(page, `${where} ${name}`);
      const tab = page.getByRole('tab').nth(1);
      if (options.coarse && await tab.isVisible()) {
        await tab.click();
        await page.waitForTimeout(400);
        await look(page, `${where} ${name}, second tab`);
      }
      quiet(problems, `${where} ${name}`);
    } catch (error) {
      fault(`${where} ${name}`, String(error).split('\n').slice(0, 3).join(' '));
    }
    await browser.close();
  }
}

(async () => {
  const names = ['furnace', 'chest', 'flow', 'draft', 'sweep', 'en_us', 'names', 'icons', 'greeting', 'presets'];
  await work('hosted dark', {hosted: true, at: '/#/workspace', dark: true});
  await work('from disk', {hosted: false, at: '/workspace', dark: false});
  await glance('finger', names, {hosted: true, at: '/#/workspace', width: 390, height: 844, coarse: true, dark: false});
  await glance('Hebrew', names, {hosted: true, at: '/#/workspace', width: 1440, height: 900, dark: true}, {'gloss.locale': 'he_IL'});
  finish('containers');
})();

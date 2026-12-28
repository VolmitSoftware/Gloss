// Values and code with a real pointer and real keys: limits of numbers, lists
// inside of lists, a dialog, a line that is dragged, the picker of a color, a
// name out of the game, and the tab Code with its suggestions. What nobody
// touches stays as it was in the file. With a mouse from the web and from
// disk; every page once with a finger and once in Hebrew.
const {open} = require('../page.cjs');
const {fault, finish, look, quiet, until} = require('../look.cjs');
const {each, field, readsLeft, undo, unfold} = require('../hand.cjs');
const {stored} = require('../stored.cjs');

const {documents, holds, keeps, names, storage} = stored(require('../documents/values.cjs'));

const button = (page, name) => page.getByRole('button', {name}).first();
const tab = (page, name) => page.getByRole('tab', {name}).first();
const shows = (page, where, words) => until(page, `${where}: ${words}`, words => document.body.textContent.includes(words), words);

async function goTo(page, name) {
  await tab(page, 'Library').click();
  await button(page, new RegExp(`^${name}\\b`)).click();
  await page.waitForTimeout(600);
}

// Goes to a part of the document that Contents lists.
async function part(page, name) {
  await tab(page, 'Contents').click();
  await button(page, name).click();
  await page.waitForTimeout(300);
}

async function limits(page, where) {
  await goTo(page, 'rules');
  await button(page, /^Chat matching/).click();
  const depth = field(page, 'Maximum expression nesting');
  const reads = async (value, after) => {
    if (await depth.inputValue() !== value) fault(where, `${after} the field has "${await depth.inputValue()}" instead of ${value}`);
  };
  await depth.fill('500');
  await shows(page, where, 'At most 128');
  await look(page, `${where} out of range`);
  await page.waitForTimeout(700);
  await keeps(page, `${where} out of range`, 'rules', ['matching']);
  await page.keyboard.press('Tab');
  await reads('32', 'left with 500');
  await depth.fill('64');
  await page.keyboard.press('ArrowUp');
  await page.keyboard.press('Shift+ArrowDown');
  await page.keyboard.press('Enter');
  await reads('55', 'after two steps');
  await holds(page, where, 'rules', 'matching/maxNestingDepth', 55);
  await depth.fill('');
  await page.keyboard.press('Tab');
  await reads('55', 'left empty');
  await undo(page);
  await holds(page, where, 'rules', 'matching', documents.rules[1].matching);
}

async function steps(page, where) {
  await goTo(page, 'rules');
  await part(page, /^Join/);
  await button(page, 'Add action').click();
  await look(page, `${where} new action`);
  await page.getByRole('menuitem', {name: 'Message', exact: true}).first().click();
  const words = page.getByRole('textbox', {name: 'Message', exact: true}).first();
  await words.fill('&aHello');
  await words.press('Tab');
  await holds(page, where, 'rules', 'on/1/do/1', {type: 'message', message: '&aHello'});
  await part(page, /^visits/);
  await field(page, 'Default').fill('5');
  await field(page, 'Default').press('Tab');
  await holds(page, where, 'rules', 'state/visits', {...documents.rules[1].state.visits, default: 5});
  await keeps(page, where, 'rules', ['x-note', 'matching', 'on/0', 'on/1/x-note', 'on/1/when', 'on/1/do/0', 'on/2']);
  await look(page, where);
}

async function dialog(page, where) {
  await goTo(page, 'rules');
  await part(page, /^Command/);
  await button(page, /^1\. Dialog/).click();
  await field(page, 'Title').fill('Market');
  await field(page, 'Title').press('Tab');
  const place = 'on/2/do/0';
  await holds(page, where, 'rules', `${place}/title`, 'Market');
  await field(page, 'Timeout').fill('600');
  await field(page, 'Timeout').press('Enter');
  await holds(page, where, 'rules', `${place}/timeoutTicks`, 600);
  await page.getByRole('switch', {name: 'Escape closes'}).or(page.getByRole('radio', {name: 'Off'})).first().focus();
  await page.keyboard.press('Space');
  await holds(page, where, 'rules', `${place}/escape`, false);
  await button(page, /^1\. &?a?Buy/).click();
  await button(page, /^1\. Command/).click();
  await look(page, `${where} opened`);
  await keeps(page, where, 'rules', ['x-note', 'on/0', ...['kind', 'x-note', 'body', 'inputs', 'buttons', 'unsupported'].map(key => `${place}/${key}`)]);
}

async function lines(page, where) {
  await goTo(page, 'board');
  await tab(page, /^Properties/).click();
  // The grip stands before the entry.
  const grip = async number => {
    const row = await button(page, new RegExp(`^${number}\\. `)).boundingBox();
    return [row.x - 8, row.y + row.height / 2];
  };
  const [from, to] = [await grip(1), await grip(3)];
  await page.mouse.move(...from);
  await page.mouse.down();
  await page.mouse.move(from[0], from[1] + 20, {steps: 4});
  await page.waitForTimeout(100);
  await page.mouse.move(to[0], to[1] + 8, {steps: 6});
  await page.waitForTimeout(100);
  await page.mouse.up();
  await holds(page, where, 'board', 'lines', ['&7Trade here', '&aOpen', '&6Market']);
  await undo(page);
  await holds(page, where, 'board', 'lines', documents.board[1].lines);

  // The menu of an entry does the same without a pointer.
  await button(page, /^More, 1\./).focus();
  await page.keyboard.press('Enter');
  await page.getByRole('menuitem', {name: 'Move down'}).focus();
  await page.keyboard.press('Enter');
  await holds(page, where, 'board', 'lines', ['&7Trade here', '&6Market', '&aOpen']);
  await undo(page);
  await holds(page, where, 'board', 'lines', documents.board[1].lines);
  await keeps(page, where, 'board', ['x-note', 'style', 'anchor']);
}

async function picks(page, where) {
  await goTo(page, 'pin');
  await tab(page, /^Properties/).click();
  await button(page, /^Color: /).click();
  await look(page, `${where} color`);
  await button(page, 'Aqua').click();
  await holds(page, where, 'pin', 'color', '#55FFFF');
  await page.keyboard.press('Escape');
  await button(page, /^Beam/).click();
  const material = field(page, /^Material/);
  await material.click();
  await page.keyboard.press('ControlOrMeta+a');
  await page.keyboard.type('glowst');
  await until(page, `${where} names of the game`, () => document.querySelector('[role=option]') !== null);
  await look(page, `${where} material`);
  await page.keyboard.press('Enter');
  await holds(page, where, 'pin', 'beam/material', 'minecraft:glowstone');
  await keeps(page, where, 'pin', ['anchor', 'label', 'beam/height']);
}

const code = page => page.getByRole('textbox', {name: 'Code', exact: true});

async function source(page, where) {
  await goTo(page, 'pin');
  await tab(page, 'Code').click();
  const before = await code(page).inputValue();
  // Behind the comma of the label.
  await code(page).evaluate(one => {
    const place = one.value.indexOf('\n', one.value.indexOf('"label"'));
    one.focus();
    one.setSelectionRange(place, place);
  });
  await page.keyboard.type('\n  "hideW');
  await until(page, `${where} suggestions`, () => document.querySelector('[role=option]')?.textContent.startsWith('hideWithin') === true);
  await look(page, `${where} suggestions`);
  await page.keyboard.press('Enter');
  if (!/"hideWithin": 0,/.test(await code(page).inputValue())) fault(where, 'Enter did not take the suggestion');
  await page.keyboard.press('Backspace');
  await page.keyboard.type('6');
  await keeps(page, `${where} before Apply`, 'pin', ['hideWithin']);
  await page.keyboard.press('ControlOrMeta+s');
  await holds(page, where, 'pin', 'hideWithin', 6);

  await page.keyboard.press('ControlOrMeta+a');
  await page.keyboard.type('{"label": ');
  await look(page, `${where} half a text`);
  await button(page, 'Apply').click();
  await shows(page, where, 'Cannot be applied');
  await look(page, `${where} refused`);
  await holds(page, where, 'pin', 'hideWithin', 6);
  await button(page, 'Revert').click();
  const back = await code(page).inputValue();
  if (!back.includes('"hideWithin": 6') || back.length < before.length) fault(where, 'Revert did not bring the file back');
}

async function work(where, options) {
  const {browser, page, problems} = await open({width: 1440, height: 900, ...options, storage: storage('rules')});
  await each(page, where, {limits, steps, dialog, lines, picks, source});
  quiet(problems, where);
  await browser.close();
}

// Properties with everything open, and Code.
async function glance(where, options, more) {
  for (const name of names) {
    const {browser, page, problems} = await open({...options, storage: storage(name, more)});
    page.setDefaultTimeout(30000);
    try {
      await page.waitForTimeout(1000);
      const tabs = page.locator('main [role=tab]');
      const last = await tabs.count() - 1;
      await tabs.nth(last - 1).click();
      await unfold(page);
      await page.waitForTimeout(300);
      await look(page, `${where} ${name}`);
      await readsLeft(page, `${where} ${name}`);
      await tabs.nth(last).click();
      await page.waitForTimeout(400);
      await look(page, `${where} ${name}, Code`);
      await readsLeft(page, `${where} ${name}, Code`);
      quiet(problems, `${where} ${name}`);
    } catch (error) {
      fault(`${where} ${name}`, String(error).split('\n').slice(0, 3).join(' '));
    }
    await browser.close();
  }
}

(async () => {
  await work('hosted dark', {hosted: true, at: '/#/workspace', dark: true});
  await work('from disk', {hosted: false, at: '/workspace', dark: false});
  await glance('finger', {hosted: true, at: '/#/workspace', width: 390, height: 844, coarse: true, dark: false});
  await glance('Hebrew', {hosted: true, at: '/#/workspace', width: 1440, height: 900, dark: true}, {'gloss.locale': 'he_IL'});
  finish('values');
})();

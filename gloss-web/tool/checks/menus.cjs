// The canvas of menus and Play with a real pointer: drag, band, the way around
// and closer, the menu of a right press, both cameras, keys that are held, the
// list of actions. With a mouse from the web and from disk, with a finger, and
// once in Hebrew.
const {open} = require('../page.cjs');
const {fault, finish, look, quiet, until} = require('../look.cjs');
const {drag} = require('../hand.cjs');
const {stored} = require('../stored.cjs');

const button = (id, x, y, command) => ({
  id, offset: [x, y, 0],
  data: {type: 'button', highlightModifier: 0.08, icon: {type: 'text', text: `&a&l${id}`}, actions: [{type: 'command', source: 'player', command}]},
});
const menu = {
  offset: [0, 1.7, 2.5], lockPosition: false, followPlayer: false, maxDistance: 4, closeOnDeath: true, closeOnTeleport: true,
  components: [button('LEFT', -1.2, 0, '/left'), button('MIDDLE', 0, 0.6, '/middle'), button('RIGHT', 1.2, 0, '/right')],
};
const {storage} = stored({shop: ['menu', menu]});

const same = (a, b, by) => Math.abs(a - b) <= by;
// The x of the component that Properties shows.
const offset = page => page.evaluate(() => Number(document.querySelector('input[id$=".offset"]')?.value ?? NaN));
const footer = page => page.evaluate(() => document.querySelector('footer').textContent);

// Where the pointer is in the world, from the footer.
async function reading(page, x, y) {
  await page.mouse.move(x, y);
  await page.waitForTimeout(120);
  const found = /x (-?[\d.]+) y (-?[\d.]+)/.exec(await footer(page));
  return found && {x: Number(found[1]), y: Number(found[2])};
}

// From blocks to pixels, measured at two points.
async function places(page) {
  const box = await page.locator('#menu-canvas').boundingBox();
  const [ax, ay] = [box.x + box.width * .25, box.y + box.height * .25];
  const [bx, by] = [box.x + box.width * .75, box.y + box.height * .75];
  const a = await reading(page, ax, ay), b = await reading(page, bx, by);
  if (!a || !b) return null;
  const across = (bx - ax) / (b.x - a.x), down = (by - ay) / (b.y - a.y);
  return {
    box, scale: across,
    at: (x, y) => [ax + (x - a.x) * across, ay + (y - a.y) * down],
    of: component => [ax + (component.offset[0] + menu.offset[0] - a.x) * across, ay + (component.offset[1] + menu.offset[1] - .325 - a.y) * down],
  };
}

async function design(page, where) {
  await page.waitForTimeout(800);
  const canvas = await places(page);
  if (!canvas) return fault(where, 'the footer says no place');
  const [left, middle, right] = menu.components;

  await drag(page, canvas.of(middle), [canvas.of(middle)[0] + canvas.scale, canvas.of(middle)[1]]);
  if (!same(await offset(page), 1, .06)) fault(where, `a drag put MIDDLE at ${await offset(page)}`);
  await page.keyboard.press('ControlOrMeta+z');
  await page.waitForTimeout(250);
  if (await offset(page) !== 0) fault(where, `Undo left MIDDLE at ${await offset(page)}`);

  const corner = canvas.of(left), end = canvas.of(right);
  await drag(page, [corner[0] - canvas.scale * .7, corner[1] + canvas.scale * .5], [end[0] + canvas.scale * .7, end[1] - canvas.scale * .2]);
  await until(page, `${where} band`, () => /2/.test(document.querySelector('#stage [role=status]')?.textContent ?? ''));
  await page.keyboard.press('Escape');

  const [x, y] = [canvas.box.x + canvas.box.width / 2, canvas.box.y + canvas.box.height * .8];
  const before = await reading(page, x, y);
  await drag(page, [x, y], [x + 100, y], {button: 'middle'});
  const after = await reading(page, x + 100, y);
  if (!before || !after || !same(before.x, after.x, .03)) fault(where, `the middle button moved the view from ${before?.x} to ${after?.x}`);

  const zoom = async () => Number(/(\d+)%/.exec(await footer(page))?.[1]);
  const small = await zoom();
  await page.keyboard.down('Control');
  await page.mouse.wheel(0, -240);
  await page.keyboard.up('Control');
  await page.waitForTimeout(300);
  if (!(await zoom() > small)) fault(where, 'a pinch did not zoom');
  await page.keyboard.press('0');
  await page.waitForTimeout(300);

  const again = await places(page);
  const spot = again.of(left);
  await page.mouse.click(...spot, {button: 'right'});
  if (await until(page, `${where} menu`, () => document.querySelector('[role=menu]') !== null)) {
    const hangs = await page.locator('[role=menu]').first().boundingBox();
    const beside = same(hangs.x, spot[0], 12) || same(hangs.x + hangs.width, spot[0], 12);
    if (!beside) fault(where, `the menu hangs ${Math.round(hangs.x - spot[0])} px from the press`);
    await look(page, `${where} menu`);
    await page.keyboard.press('Escape');
    await until(page, `${where} menu closes`, () => document.querySelector('[role=menu]') === null);
  }
  await page.locator('#menu-canvas [role=application]').focus();
  await page.keyboard.press('ArrowRight');
  await page.waitForTimeout(250);
  if (!(await offset(page) > -1.2)) fault(where, 'an arrow key moved nothing');
  await page.keyboard.press('ControlOrMeta+z');
  await page.waitForTimeout(300);
  await look(page, where);
}

const world = '#stage [role=application]';
const words = ['LEFT', 'MIDDLE', 'RIGHT'];
// The middle of every button as the last picture shows it.
const shown = page => page.evaluate(words => words.map(word => document.querySelector(`#stage button[aria-label="${word}"]`))
  .filter(one => one && one.style.visibility === 'visible').map(one => one.getBoundingClientRect())
  .map(box => ({x: box.x + box.width / 2, y: box.y + box.height / 2})), words);
// Waits until the world stands still: LEFT keeps its place for 30 pictures.
const settled = page => page.evaluate(() => new Promise(done => {
  let before = '', same = 0;
  const next = () => {
    const box = document.querySelector('#stage button[aria-label="LEFT"]')?.getBoundingClientRect();
    const now = box ? `${Math.round(box.x)} ${Math.round(box.y)}` : '';
    same = now === before ? same + 1 : 0;
    before = now;
    same < 30 ? requestAnimationFrame(next) : done();
  };
  next();
}));
const log = page => page.evaluate(() => document.querySelector('#menu-action-log')?.textContent ?? '');

const ready = (page, where) => until(page, `${where} world`, words => words.every(word =>
  document.querySelector(`#stage button[aria-label="${word}"]`)?.style.visibility === 'visible'), words);

async function play(page, where) {
  await page.keyboard.press('p');
  if (!await ready(page, where)) return;
  await page.waitForTimeout(1200);
  await settled(page);
  const [first] = await shown(page);
  await page.mouse.click(first.x, first.y);
  await until(page, `${where} press`, () => document.querySelector('#menu-action-log')?.textContent.includes('/left'));

  const lines = (await log(page)).length;
  await drag(page, [first.x + 60, first.y + 160], [first.x + 200, first.y + 160]);
  await page.waitForTimeout(500);
  await settled(page);
  const [turned] = await shown(page);
  if (!turned || same(turned.x, first.x, 3)) fault(where, 'a drag did not turn the view');
  if ((await log(page)).length !== lines) fault(where, 'a drag ran an action');
  await look(page, where);

  for (const key of ['1', '2', '3', '4', '5']) await page.keyboard.press(key);
  await page.waitForTimeout(200);
  for (const key of ['1', '2', '3', '4', '5']) await page.keyboard.press(key);

  // The second camera is the player's eyes. He walks away until the menu closes.
  await page.locator('#stage [role=radio]').last().click();
  await page.locator(world).last().focus();
  await page.waitForTimeout(500);
  await page.keyboard.down('s');
  const closed = await until(page, `${where} walk`, words => words.every(word => !document.querySelector(`#stage button[aria-label="${word}"]`)), words);
  await page.keyboard.up('s');
  if (closed) {
    await look(page, `${where} closed`);
    // Any press opens it again where he stands now.
    const box = await page.locator(world).last().boundingBox();
    await page.mouse.click(box.x + box.width / 2, box.y + box.height / 2);
    await ready(page, `${where} opens again`);
  }
  await page.locator('#stage [role=radio]').first().click();
}

async function mouse(hosted, more = {}) {
  const where = `${hosted ? 'hosted' : 'from disk'}${more['gloss.locale'] ? ' in Hebrew' : ''}`;
  const {browser, page, problems} = await open({hosted, at: hosted ? '/#/workspace' : '/workspace', storage: storage('shop', more)});
  try {
    if (!await until(page, where, () => document.querySelector('#menu-canvas canvas') !== null)) return;
    await design(page, `Design ${where}`);
    await play(page, `Play ${where}`);
  } finally {
    quiet(problems, where);
    await browser.close();
  }
}

async function finger() {
  const where = 'with a finger';
  const {browser, page, problems} = await open({hosted: true, at: '/#/workspace', width: 390, height: 844, coarse: true, storage: storage()});
  try {
    if (!await until(page, where, () => document.querySelector('#menu-canvas canvas') !== null)) return;
    await page.waitForTimeout(800);
    await look(page, `Design ${where}`);
    const box = await page.locator('#menu-canvas').boundingBox();
    // The middle of the menu stands in the middle of the canvas.
    await page.touchscreen.tap(box.x + box.width / 2, box.y + box.height * .2);
    await page.locator('main [role=tab]').nth(2).click();
    if (!await ready(page, `Play ${where}`)) return;
    await page.waitForTimeout(1200);
    await look(page, `Play ${where}`);
    await settled(page);
    const [first] = await shown(page);
    await page.touchscreen.tap(first.x, first.y);
    await page.waitForTimeout(400);
    await page.locator('main [role=tab]').nth(3).click();
    await until(page, `${where} press`, () => document.querySelector('#menu-action-log')?.textContent.includes('/left'));
    await look(page, `Actions ${where}`);
  } finally {
    quiet(problems, where);
    await browser.close();
  }
}

(async () => {
  await mouse(true);
  await mouse(false);
  await mouse(true, {'gloss.locale': 'he_IL'});
  await finger();
  finish('menus');
})();

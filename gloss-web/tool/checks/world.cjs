// The kinds that stand in the world: each of them on its stage and in all of
// its parts, and what a person does there: write a line, turn and zoom the
// camera, throw a stack, hit a creature, change the sample. With a mouse from
// the web and from disk, with a finger, and once in Hebrew.
const {open} = require('../page.cjs');
const {field} = require('../hand.cjs');
const {fault, finish, look, quiet, until} = require('../look.cjs');
const {picture, press, repaints, returns} = require('../stage.cjs');
const {stored} = require('../stored.cjs');

// The clouds go on, whatever the camera does.
const [still, turned] = [0.04, 0.1];

const {address, documents, names, storage} = stored(require('../documents/world.cjs'));

async function go(page, kind) {
  page.setDefaultTimeout(30000);
  await page.evaluate(at => { location.hash = at; }, address(kind));
  await until(page, `opens ${kind}`, name => document.querySelector('main')?.textContent.includes(name) === true, documents[kind][2]);
  await page.waitForTimeout(200);
}

// The painted things by their names, which are what is written on them.
const thing = (page, wanted) => page.locator('#stage [role=application] [aria-label]').and(page.getByLabel(wanted)).last();
const shows = (page, where, wanted) => until(page, `${where}: ${wanted}`, wanted => [...document.querySelectorAll('#stage [role=application] [aria-label]')]
  .some(one => one.getAttribute('aria-label').replace(/\s+/g, ' ').includes(wanted)), wanted);
// The middle of a thing and its height.
const middle = async (page, wanted) => {
  const box = await thing(page, wanted).boundingBox();
  return box === null ? null : [box.x + box.width / 2, box.y + box.height / 2, box.height];
};
const far = (a, b) => a === null || b === null ? 0 : Math.hypot(a[0] - b[0], a[1] - b[1]);

// Presses Again and says where the thing is two pictures later. With `flies`
// it presses Pause as soon as the thing is that many pixels farther, and says
// null when it never is. The page does all of it, so that a slow machine does
// not count as flight.
const replay = (page, wanted, flies = 0) => page.getByRole('button', {name: 'Again', exact: true}).evaluate(async (button, {wanted, flies}) => {
  const place = () => {
    const box = [...document.querySelectorAll('#stage [role=application] [aria-label]')]
      .filter(one => one.getAttribute('aria-label').includes(wanted)).at(-1).getBoundingClientRect();
    return [box.x + box.width / 2, box.y + box.height / 2];
  };
  const picture = () => new Promise(requestAnimationFrame);
  button.click();
  await picture();
  await picture();
  const thrown = place();
  if (flies === 0) return thrown;
  const pause = () => [...document.querySelectorAll('#stage button, main button')]
    .find(one => (one.getAttribute('aria-label') ?? one.textContent).trim() === 'Pause');
  while (pause()) {
    const now = place();
    if (Math.hypot(now[0] - thrown[0], now[1] - thrown[1]) >= flies) {
      pause().click();
      return thrown;
    }
    await picture();
  }
  return null;
}, {wanted, flies});

const tab = (page, english) => page.locator('main [role=tab]').getByText(english, {exact: true}).first();

async function walk(page, where) {
  const count = await page.locator('main [role=tab]').count();
  for (let index = 0; index < count; index++) {
    await page.locator('main [role=tab]').nth(index).click();
    await page.waitForTimeout(200);
    await look(page, `${where}, tab ${index + 1}`);
  }
  await page.locator('main [role=tab]').first().click();
}

// Every part that Contents lists, with all groups of its page open.
async function parts(page, where) {
  await page.getByRole('tab', {name: 'Contents', exact: true}).click();
  const rows = page.getByRole('group', {name: 'Contents'}).getByRole('button');
  if (await rows.count() < 2) fault(where, 'Contents lists no parts');
  for (let index = 0; index < await rows.count(); index++) {
    const row = rows.nth(index);
    const name = await row.getAttribute('aria-label') || (await row.textContent()).trim().slice(0, 24);
    // What folds and what changes the document is no part.
    if (/^(Add|More|Delete)\b/.test(name) || await row.getAttribute('aria-expanded') !== null) continue;
    await row.click();
    await page.waitForTimeout(120);
    const folded = page.locator('aside button[aria-expanded=false]:not([aria-haspopup])');
    for (let left = 40; left > 0 && await folded.count() > 0; left--) await folded.first().click();
    await page.waitForTimeout(80);
    await look(page, `${where}, ${name}`);
  }
  await rows.first().click();
}

async function camera(page, where, wanted) {
  const start = await picture(page);
  const [, , height] = await middle(page, wanted);
  const stage = await page.locator('#stage [role=application]').last().boundingBox();
  const [x, y] = [stage.x + stage.width / 2, stage.y + stage.height * 0.8];
  await page.mouse.move(x, y);
  await page.mouse.down();
  await page.mouse.move(x + 60, y + 60, {steps: 6});
  await page.mouse.up();
  await repaints(page, `${where}: dragging turns the camera`, start, turned);
  await page.getByRole('button', {name: 'Reset view'}).click();
  await returns(page, `${where}: Reset view`, start, still);
  await page.getByRole('button', {name: 'Zoom in'}).click();
  await page.waitForTimeout(600);
  if ((await middle(page, wanted))[2] <= height) fault(where, 'Zoom in does not come closer');
  await page.getByRole('button', {name: 'Reset view'}).click();
  await returns(page, `${where}: Reset view after Zoom in`, start, still);
  await page.locator('#stage [role=application]').last().focus();
  await page.keyboard.down('d');
  await repaints(page, `${where}: the keys move the camera`, start, turned);
  await page.keyboard.up('d');
  await page.getByRole('button', {name: 'Reset view'}).click();
}

async function write(page, label, value) {
  const input = field(page.getByRole('dialog', {name: 'Sample'}), label);
  await input.fill(value);
  await input.press('Enter');
}

async function sample(page, act) {
  await page.getByRole('button', {name: 'Sample', exact: true}).click();
  await page.waitForTimeout(150);
  await act();
  await page.keyboard.press('Escape');
}

async function task(page, where) {
  await go(page, 'hologram');
  await shows(page, where, 'Builder, the diner is open');
  await camera(page, `${where}, hologram`, 'the diner is open');
  // An item among the lines has lines of its own before it.
  await page.getByRole('button', {name: 'Add line'}).last().click();
  await page.getByRole('menuitem', {name: 'Text', exact: true}).click({timeout: 2000}).catch(() => {});
  await page.waitForTimeout(150);
  await page.keyboard.type('&aOpen all night');
  await page.keyboard.press('Enter');
  await shows(page, `${where}, a new line`, 'Open all night');
  await page.getByRole('button', {name: /^Undo/}).click();

  await go(page, 'marker');
  await shows(page, where, 'Sawmill');
  await sample(page, () => write(page, 'Distance', '3'));
  await until(page, `${where}, marker: says what hides it`, () => document.querySelector('main').textContent.includes('Hidden within 4 blocks'));

  await go(page, 'nametag');
  await shows(page, `${where}, nametag`, '[default] Builder');

  await go(page, 'entityOverlays');
  await shows(page, `${where}, overlay`, '14/20');
  await press(page, thing(page, 'Zombie'));
  await until(page, `${where}, overlay after a hit`, () => {
    const health = /(\d+)\/20/.exec([...document.querySelectorAll('#stage [aria-label]')].map(one => one.getAttribute('aria-label')).join(' '));
    return health !== null && Number(health[1]) < 14;
  });

  await go(page, 'realDrops');
  await sample(page, () => write(page, 'Item', 'diamond'));
  await shows(page, `${where}, drops`, 'Diamond');
  const thrown = await replay(page, 'Diamond', 100);
  if (thrown === null) return fault(where, 'the stack does not fly');
  await page.waitForTimeout(100);
  const held = await middle(page, 'Diamond');
  await page.waitForTimeout(300);
  if (far(held, await middle(page, 'Diamond')) > 0.5) fault(where, 'Pause does not hold the stack');
  await page.waitForTimeout(2500);
  const again = await replay(page, 'Diamond');
  if (far(again, thrown) > far(again, held)) fault(where, 'Again after a pause does not begin with the throw');
}

async function mouse() {
  const {browser, page, problems} = await open({hosted: true, at: `/#${address('hologram')}`, width: 1440, height: 900, storage: storage()});
  try {
    for (const kind of names) {
      await go(page, kind);
      await walk(page, `1440 ${kind}`);
      await parts(page, `1440 ${kind}`);
    }
    await page.emulateMedia({colorScheme: 'light'});
    await task(page, '1440');
  } finally {
    quiet(problems, 'with a mouse');
    await browser.close();
  }
}

async function finger() {
  const {browser, page, problems} = await open({hosted: true, at: `/#${address('hologram')}`, width: 390, height: 844, coarse: true, storage: storage()});
  try {
    for (const kind of names) {
      await go(page, kind);
      await walk(page, `390 ${kind}`);
    }
    await go(page, 'nameplate');
    await tab(page, 'Design').click();
    await shows(page, '390', 'Builder');
    await page.getByRole('button', {name: 'Sample', exact: true}).click();
    await page.waitForTimeout(400);
    await look(page, '390 sample');
    await write(page, 'Name', 'Laura');
    await page.keyboard.press('Escape');
    await shows(page, '390', 'Laura');
  } finally {
    quiet(problems, 'with a finger');
    await browser.close();
  }
}

async function disk() {
  const {browser, page, problems} = await open({at: address('hologram'), width: 1440, height: 900, storage: storage()});
  try {
    await task(page, 'from disk');
  } finally {
    quiet(problems, 'from disk');
    await browser.close();
  }
}

async function hebrew() {
  const {browser, page, problems} = await open({
    hosted: true, at: `/#${address('hologram')}`, width: 1440, height: 900, dark: false, storage: storage('hologram', {'gloss.locale': 'he_IL'}),
  });
  try {
    await until(page, 'Hebrew', () => document.documentElement.dir === 'rtl');
    for (const kind of names) {
      await go(page, kind);
      await walk(page, `Hebrew ${kind}`);
    }
    // The world does not turn around with the page.
    await go(page, 'hologram');
    await shows(page, 'Hebrew', 'the diner is open');
  } finally {
    quiet(problems, 'in Hebrew');
    await browser.close();
  }
}

(async () => {
  const some = process.argv.slice(2);
  for (const part of [mouse, finger, disk, hebrew].filter(one => !some.length || some.includes(one.name))) {
    await part().catch(error => fault(part.name, String(error).split('\n').slice(0, 3).join(' ')));
  }
  finish('world');
})();

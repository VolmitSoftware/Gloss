// The frame around every screen: sizes, one level of box, names, no sideways
// overflow, in light and dark, with a mouse and with a finger, with forced
// colors and with less motion, from the web and from disk.
const {open} = require('../page.cjs');
const {fault, finish, look, quiet, until} = require('../look.cjs');

const workspace = '/#/workspace';
const ready = () => document.querySelector('[role=tablist][aria-label=View], [role=tablist] [role=tab]') !== null;
const height = (page, selector) => page.evaluate(
  name => Math.round(document.querySelector(name)?.getBoundingClientRect().height ?? 0), selector);

// The tabs of the open document, by their names.
const tabs = page => page.locator('main [role=tab]').evaluateAll(all => all.map(tab => tab.getAttribute('aria-label') || tab.textContent.trim()));

async function walk(page, where) {
  for (const name of await tabs(page)) {
    await page.locator('main [role=tab]').getByText(name.split(' ')[0], {exact: true}).first().click();
    await page.waitForTimeout(150);
    await look(page, `${where} ${name}`);
  }
}

async function mouse() {
  const {browser, page, problems} = await open({hosted: true, at: workspace, width: 1600, height: 1000, storage: {'gloss.mode': 'advanced'}});
  try {
    if (!await until(page, 'workspace', ready)) return;
    if (await height(page, '#toolbar') !== 38) fault('toolbar', `${await height(page, '#toolbar')} px high`);
    if (await height(page, 'footer') !== 26) fault('footer', `${await height(page, 'footer')} px high`);
    for (const width of [1600, 1440, 1024, 768, 720]) {
      await page.setViewportSize({width, height: width > 1024 ? 1000 : 900});
      for (const colorScheme of ['dark', 'light']) {
        await page.emulateMedia({colorScheme});
        await page.waitForTimeout(200);
        await walk(page, `${width} ${colorScheme}`);
      }
    }
    await page.setViewportSize({width: 1440, height: 900});
    for (const [key, what] of [['ControlOrMeta+k', 'Search'], ['n', 'New document'], ['?', 'Keyboard shortcuts']]) {
      await page.keyboard.press(key);
      if (await until(page, `${what} by ${key}`, () => document.querySelector('dialog[open]') !== null)) await look(page, what);
      await page.keyboard.press('Escape');
      await until(page, `${what} closes`, () => document.querySelector('dialog[open]') === null);
    }
    await page.keyboard.press('j');
    await page.waitForTimeout(150);
    await look(page, 'Problems');

    await page.emulateMedia({forcedColors: 'active'});
    await page.waitForTimeout(150);
    await look(page, 'forced colors');
    await page.emulateMedia({forcedColors: 'none', reducedMotion: 'reduce'});
    await page.locator('main [role=tab]').last().click();
    const moving = await page.evaluate(() => document.getAnimations()
      .filter(one => one.playState === 'running' && one.effect.getComputedTiming().duration > 1).length);
    if (moving) fault('less motion', `${moving} parts move`);
  } finally {
    quiet(problems, 'with a mouse');
    await browser.close();
  }
}

async function finger() {
  const {browser, page, problems} = await open({hosted: true, at: workspace, width: 390, height: 844, coarse: true, storage: {'gloss.mode': 'advanced'}});
  try {
    if (!await until(page, 'workspace at 390', ready)) return;
    for (const colorScheme of ['dark', 'light']) {
      await page.emulateMedia({colorScheme});
      await page.waitForTimeout(200);
      await walk(page, `390 ${colorScheme}`);
    }
    await page.getByRole('button', {name: 'Show library'}).click();
    await page.waitForTimeout(400);
    await look(page, '390 side column');
    await page.keyboard.press('Escape');
    await page.waitForTimeout(400);
    await page.getByRole('button', {name: 'Search', exact: true}).click();
    await until(page, 'Search at 390', () => {
      const box = document.querySelector('dialog[open]')?.getBoundingClientRect();
      return box !== undefined && box.width === innerWidth && Math.abs(box.height - innerHeight) < 2;
    });
    await look(page, '390 Search');
  } finally {
    quiet(problems, 'with a finger');
    await browser.close();
  }
}

// The other places, once in Hebrew and once from disk.
async function places() {
  for (const [at, hosted, storage] of [
    ['/', true, {}], ['/pair', true, {'gloss.locale': 'he_IL'}], ['/workspace', true, {'gloss.locale': 'he_IL'}],
    ['/', false, {}], ['/pair', false, {}], ['/workspace', false, {}],
  ]) {
    const where = `${at} ${hosted ? 'hosted' : 'from disk'}`;
    const {browser, page, problems} = await open({hosted, at: hosted ? `/#${at}` : at, storage});
    try {
      if (!await until(page, where, () => document.querySelector('footer') !== null)) continue;
      await page.waitForTimeout(300);
      await look(page, where);
      const direction = await page.evaluate(() => document.documentElement.dir || 'ltr');
      if (direction !== (storage['gloss.locale'] ? 'rtl' : 'ltr')) fault(where, `reads ${direction}`);
    } finally {
      quiet(problems, where);
      await browser.close();
    }
  }
}

(async () => {
  await mouse();
  await finger();
  await places();
  finish('frame');
})();

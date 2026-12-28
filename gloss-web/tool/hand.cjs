// What a person does on a page: finds a control by its name, types, chooses,
// drags and takes back.
const {fault} = require('./look.cjs');

const named = (page, role, name) => page.getByRole(role, {name, exact: true}).first();
const button = (page, name) => named(page, 'button', name);
const field = (page, name) => ['textbox', 'spinbutton', 'combobox']
  .map(role => page.getByRole(role, {name, exact: true})).reduce((all, one) => all.or(one)).first();

async function type(page, name, value) {
  await field(page, name).fill(value);
  await field(page, name).press('Tab');
}

async function undo(page, times = 1) {
  for (let time = 0; time < times; time++) await page.getByRole('button', {name: /^Undo/}).first().click();
}

async function drag(page, from, to, {button: which = 'left', key} = {}) {
  await page.mouse.move(...from);
  if (key) await page.keyboard.down(key);
  await page.mouse.down({button: which});
  await page.mouse.move((from[0] + to[0]) / 2, (from[1] + to[1]) / 2, {steps: 3});
  await page.mouse.move(...to, {steps: 3});
  await page.mouse.up({button: which});
  if (key) await page.keyboard.up(key);
}

// Opens everything that is folded in `where`.
async function unfold(page, where = 'main') {
  const folded = page.locator(`${where} button[aria-expanded=false]:not([aria-haspopup])`);
  for (let left = 60; left > 0 && await folded.count() > 0; left--) await folded.first().click();
}

// What people type for a machine reads from the left in every language.
async function readsLeft(page, where) {
  const wrong = await page.evaluate(() => [...document.querySelectorAll('input, textarea')]
    .filter(one => one.value && /mono/i.test(getComputedStyle(one).fontFamily) && getComputedStyle(one).direction !== 'ltr')
    .map(one => `${one.getAttribute('aria-label') ?? one.id}: ${one.value.slice(0, 40)}`));
  for (const line of wrong) fault(where, `reads from the right: ${line}`);
}

// Runs the steps after each other; one that breaks does not stop the next.
async function each(page, where, steps) {
  page.setDefaultTimeout(8000);
  for (const [name, step] of Object.entries(steps)) {
    try {
      await step(page, `${where} ${name}`);
    } catch (error) {
      fault(`${where} ${name}`, String(error).split('\n').slice(0, 4).join(' '));
      await page.keyboard.press('Escape');
    }
  }
}

module.exports = {button, drag, each, field, named, readsLeft, type, undo, unfold};

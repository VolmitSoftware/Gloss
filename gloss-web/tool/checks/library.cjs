// What holds the documents together: Start, a first visit with its tour, the
// library, New document, Import, Export, Images, Settings, Problems, Search and
// Help. With a mouse from the web and from disk, with a finger, and in Hebrew.
const fs = require('fs');
const os = require('os');
const path = require('path');
const {open} = require('../page.cjs');
const {fault, finish, look, quiet, until} = require('../look.cjs');

const fixtures = path.resolve(__dirname, '../../app/test/demo/fixtures');
const languages = path.resolve(__dirname, '../../app/l10n');
const fixture = name => JSON.parse(fs.readFileSync(path.join(fixtures, `${name}.json`), 'utf8'));
const workspaceId = '9a381063-dfbb-4378-a923-95ae12b8843d';
const folder = {id: '00000000-0000-4000-8000-0000000000f1', title: 'Shops', parentId: null, updatedAt: 1766000000000};
const documents = [
  ['menu', 'Market', 'menu', folder.id], ['menu', 'Welcome', 'menu', null], ['hologram', 'Sawmill', 'hologram', null],
  ['scoreboard', 'Lobby board', 'scoreboard', null], ['containerPreview', 'Shulker', 'container-preview', null],
].map(([kind, title, file, folderId], index) => ({
  id: `00000000-0000-4000-8000-00000000000${index + 1}`, kind, title, runtimeId: title.toLowerCase().replace(' ', '-'),
  json: JSON.stringify(fixture(file), null, 2), updatedAt: 1766000000000, folderId,
}));
const storage = {
  'gloss.migrated.v1': '1', 'gloss.mode': 'simple',
  'gloss.workspace.v2': JSON.stringify({
    schemaVersion: 2, workspaceId, folders: [folder], documents, activeDocumentId: documents[0].id, revision: 1,
  }),
};

// A name of the interface in the language of the page.
const say = (locale, english) => {
  if (!locale) return english;
  const known = JSON.parse(fs.readFileSync(path.join(languages, `${locale}.json`), 'utf8')).messages[english];
  if (known !== undefined) return known;
  throw new Error(`No ${locale} for "${english}"`);
};

const dialog = page => page.locator('dialog[open]').last();
const focused = page => page.evaluate(() => {
  const at = document.activeElement;
  return at.getAttribute('aria-label') || at.innerText?.trim().split('\n')[0] || at.id || at.tagName;
});
const opened = (page, where, title) => until(page, `${where}: ${title} opens`, title => {
  const all = [...document.querySelectorAll('dialog[open]')];
  return all.length > 0 && all[all.length - 1].textContent.includes(title);
}, title);
const closed = (page, where) => until(page, `${where}: the dialog closes`, () => document.querySelector('dialog[open]') === null);
const says = (page, where, text) => until(page, `${where}: "${text}"`, text => document.body.innerText.includes(text), text);
const header = (page, where, title) => until(page, `${where}: ${title} is open`, title => document.querySelector('main').innerText.includes(title), title);

// Runs a command by the words of its name.
async function run(page, words) {
  await page.keyboard.press('ControlOrMeta+k');
  await opened(page, words, say(page.words, 'Search'));
  await page.keyboard.type(words);
  await page.waitForTimeout(250);
  await page.keyboard.press('Enter');
}

async function visit(where, options, work) {
  const {browser, page, problems} = await open({at: options.hosted ? '/#/workspace' : '/workspace', ...options});
  page.setDefaultTimeout(30000);
  page.words = options.storage?.['gloss.locale'];
  try {
    if (await until(page, where, () => document.querySelector('footer') !== null)) await work(page);
  } catch (error) {
    fault(where, String(error).split('\n').slice(0, 3).join(' '));
  } finally {
    quiet(problems, where, options.expected);
    await browser.close();
  }
}

// Nobody was here before: the tour by keys only, then a first document of the
// kinds that Simple knows.
async function firstVisit(width) {
  const where = `first visit at ${width}`;
  await visit(where, {hosted: true, width, height: 900, tour: true}, async page => {
    for (let step = 1; step <= 7; step++) {
      if (!await says(page, where, `Step ${step} of 7`)) return;
      const name = await focused(page);
      if (name !== (step < 7 ? 'Next' : 'Done')) fault(where, `step ${step} has the focus at "${name}"`);
      if (step === 1) await look(page, `${where}, tour`);
      await page.keyboard.press('Enter');
      await page.waitForTimeout(200);
    }
    if ((await page.locator('body').innerText()).includes('Step 7 of 7')) fault(where, 'the tour does not end');

    await page.keyboard.press('n');
    await opened(page, where, 'New document');
    if ((await dialog(page).innerText()).includes('Animation')) fault(where, 'Simple offers a kind of Advanced');
    if (await focused(page) !== 'Search kinds') fault(where, `New document starts at "${await focused(page)}"`);
    await look(page, `${where}, New document`);
    await page.keyboard.type('hologram');
    await page.keyboard.press('Enter');
    await page.waitForTimeout(200);
    await dialog(page).getByText('Blank', {exact: true}).first().click();
    await closed(page, where);
    await page.waitForTimeout(300);
    if (await focused(page) !== 'Name') fault(where, `a new document has the focus at "${await focused(page)}"`);
    await page.keyboard.press('ControlOrMeta+a');
    await page.keyboard.type('Spawn sign');
    await page.keyboard.press('Enter');
    await says(page, where, 'Spawn sign');
    await look(page, `${where}, the new document`);

    await page.reload();
    await until(page, `${where}: again`, () => document.querySelector('footer') !== null);
    await page.waitForTimeout(800);
    if ((await page.locator('body').innerText()).includes('of 7')) fault(where, 'the tour comes twice');
  });
}

// The list by keys, a document that is made, renamed, deleted and back.
async function list(where, options) {
  await visit(where, {width: 1440, storage, ...options}, async page => {
    await says(page, where, 'Sawmill');
    await look(page, where);
    await page.keyboard.press('/');
    await page.keyboard.type('sawm');
    await page.waitForTimeout(300);
    if ((await page.locator('#library-search').inputValue()) !== 'sawm') fault(where, 'the key / does not lead to the search');
    await page.keyboard.press('ArrowDown');
    await page.keyboard.press('Enter');
    await header(page, where, 'Sawmill');
    await page.keyboard.press('F2');
    await page.waitForTimeout(200);
    await page.keyboard.press('ControlOrMeta+a');
    await page.keyboard.type('Old sawmill');
    await page.keyboard.press('Enter');
    await page.locator('#library-search').fill('');
    await says(page, where, 'Old sawmill');

    await page.locator('nav, aside').getByText('Old sawmill', {exact: true}).first().click({button: 'right'});
    await page.waitForTimeout(250);
    await look(page, `${where}, menu of a document`);
    await page.getByRole('menuitem', {name: 'Delete', exact: true}).click();
    await says(page, where, 'Deleted Old sawmill');
    await page.getByRole('button', {name: 'Undo', exact: true}).last().click();
    await page.waitForTimeout(400);
    await page.locator('nav, aside').getByText('Old sawmill', {exact: true}).first().waitFor();

    await page.getByRole('tab', {name: 'Folders'}).click();
    await page.waitForTimeout(200);
    await look(page, `${where}, folders`);
    await page.getByRole('tab', {name: 'Contents'}).click();
    await page.waitForTimeout(200);
    await look(page, `${where}, contents`);
  });
}

// A file of a kind that Simple leaves out is counted and one press away.
async function files(where, options) {
  const folder = fs.mkdtempSync(path.join(os.tmpdir(), 'gloss-library-'));
  const advanced = path.join(folder, 'wave.json');
  const broken = path.join(folder, 'broken.json');
  fs.writeFileSync(advanced, JSON.stringify(fixture('animation')));
  fs.writeFileSync(broken, '{"components": [');
  try {
    await visit(where, {width: 1440, storage, ...options}, async page => {
      await says(page, where, 'Sawmill');
      await page.getByRole('button', {name: 'Import', exact: true}).first().click();
      await opened(page, where, 'Import');
      const [chooser] = await Promise.all([page.waitForEvent('filechooser'), dialog(page).getByRole('button', {name: 'Choose files'}).click()]);
      await chooser.setFiles([advanced, broken]);
      await says(page, where, 'broken.json');
      await page.waitForTimeout(300);
      await look(page, `${where}, Import`);
      await dialog(page).getByRole('button', {name: 'Import 1 file'}).click();
      await page.waitForTimeout(600);
      if (await page.locator('dialog[open]').count()) await page.keyboard.press('Escape');
      await says(page, where, '1 in Advanced');
      await page.getByText('1 in Advanced', {exact: true}).first().click();
      await until(page, `${where}: Advanced shows the animation`, () => document.querySelector('nav, aside').innerText.includes('Shared resources'));
      if (await page.evaluate(() => localStorage.getItem('gloss.mode')) !== 'advanced') fault(where, 'the mode is not kept');

      // The folder of the plugin has another name than the kind.
      await page.locator('nav, aside').getByText('Shulker', {exact: true}).first().click();
      await page.waitForTimeout(400);
      await page.getByRole('button', {name: 'Export', exact: true}).first().click();
      await opened(page, where, 'Export');
      await says(page, where, 'plugins/Gloss/previews/shulker.json');
      await look(page, `${where}, Export`);
      const [download] = await Promise.all([page.waitForEvent('download'), dialog(page).getByRole('button', {name: /^Download/}).last().click()]);
      if (download.suggestedFilename() !== 'shulker.json') fault(where, `saves ${download.suggestedFilename()}`);
    });
  } finally {
    for (const file of [advanced, broken]) fs.unlinkSync(file);
    fs.rmdirSync(folder);
  }
}

// Every other dialog opens by its name, holds the focus and closes by Escape.
async function dialogs(where, options) {
  await visit(where, {width: 1440, storage: {...storage, 'gloss.mode': 'advanced'}, ...options}, async page => {
    await says(page, where, 'Market');
    const t = english => say(page.words, english);
    for (const [words, title] of [
      ['Images', 'Images'], ['Settings', 'Settings'], ['Help', 'Help'], ['Keyboard shortcuts', 'Keyboard shortcuts'],
      ['New document', 'New document'], ['Move to folder', 'Move to folder'], ['Change runtime id', 'Change runtime id'],
    ]) {
      await run(page, t(words));
      if (!await opened(page, where, t(title))) continue;
      await page.waitForTimeout(250);
      await look(page, `${where}, ${title}`);
      if (!await page.evaluate(() => document.activeElement?.closest('dialog[open]') !== null)) fault(where, `${title} does not take the focus`);
      await page.keyboard.press('Escape');
      await closed(page, `${where}, ${title}`);
    }
    await page.keyboard.press('j');
    await page.waitForTimeout(300);
    await look(page, `${where}, Problems`);
  });
}

async function start(where, options) {
  await visit(where, {width: 1440, storage, ...options, at: options.hosted ? '/#/' : '/'}, async page => {
    const t = english => say(page.words, english);
    await says(page, where, t('This browser'));
    await look(page, where);
    await page.keyboard.press('Enter');
    await until(page, `${where}: Enter goes on where one was`, () => location.hash.includes('/workspace'));
  });
}

(async () => {
  const hebrew = {...storage, 'gloss.locale': 'he_IL'};
  const finger = {hosted: true, width: 390, height: 844, coarse: true};
  await firstVisit(1440);
  await firstVisit(390);
  await list('hosted', {hosted: true});
  await list('from disk', {});
  await files('files', {hosted: true});
  await files('files from disk', {});
  await dialogs('dialogs', {hosted: true});
  await dialogs('dialogs in light', {hosted: true, dark: false, width: 768, height: 1024});
  await dialogs('dialogs by finger', {...finger, storage: {...storage, 'gloss.mode': 'advanced'}});
  await dialogs('dialogs in Hebrew', {hosted: true, storage: {...hebrew, 'gloss.mode': 'advanced'}});
  await start('start', {hosted: true});
  await start('start from disk', {});
  await start('start by finger in Hebrew', {...finger, storage: hebrew});
  finish('library');
})();

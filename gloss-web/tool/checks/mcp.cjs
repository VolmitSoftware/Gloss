// The downloaded gloss-mcp.mjs as a process with an MCP client, and the page
// in the browser. No port is opened: the check carries the sockets of the page
// to the process.
//   node tool/checks/mcp.cjs [working, pictures, paired, blocked or disk]
//   SHOTS_DIR=folder  keeps pictures of the panel and those of the program
const assert = require('assert/strict');
const fs = require('fs');
const os = require('os');
const path = require('path');
const {pathToFileURL} = require('url');

const {glossServer} = require('../gloss.cjs');
const {button, field, undo} = require('../hand.cjs');
const {fault, finish, look} = require('../look.cjs');
const {open} = require('../page.cjs');
const {stored} = require('../stored.cjs');
const everything = require('../documents/all.cjs');

const port = 28462;
const folder = fs.mkdtempSync(path.join(os.tmpdir(), 'gloss-mcp-'));
const running = new Set();
let Program;

const place = {schemaVersion: 1, revision: 1, anchor: {world: 'world', x: 0, y: 64, z: 0}, label: 'Diner', color: '#FFAA00'};
const town = stored({diner: ['marker', place], sawmill: ['marker', {...place, label: 'Sawmill'}], hub: everything.hub});
const diner = 'markers/diner.json', sawmill = 'markers/sawmill.json';

const panelOf = page => ({
  mark: page.getByRole('contentinfo').getByRole('button', {name: /^Agent access \(MCP\)/}),
  access: name => page.getByRole('radiogroup', {name: 'Access'}).getByRole('radio', {name}),
  says: text => page.getByRole('status').filter({hasText: text}).first().waitFor(),
});
const picture = (page, name) => process.env.SHOTS_DIR && page.screenshot({path: path.join(process.env.SHOTS_DIR, `mcp-${name}.png`)});

/** Runs [work] on an open page. The sockets of the page go to the program that was started last. */
async function visit(options, work) {
  const programs = {now: null, dialled: 0}, origin = options.hosted ? 'https://editor.test' : 'null';
  const {browser, context, page, problems} = await open({
    locale: 'en-US', storage: town.storage('diner'), at: options.hosted ? '/#/workspace' : '/workspace', ...options,
    socket(line) {
      if (line.url() !== `ws://127.0.0.1:${port}/mcp`) return options.socket ? options.socket(line) : line.close();
      programs.dialled += 1;
      return programs.now ? programs.now.carry(line, origin) : line.close();
    },
  });
  context.setDefaultTimeout(10000);
  const start = file => {
    programs.now = new Program(file, port);
    running.add(programs.now);
    return programs.now;
  };
  const download = async () => {
    const [saved] = await Promise.all([page.waitForEvent('download'), button(page, 'Download gloss-mcp.mjs').click()]);
    assert.equal(saved.suggestedFilename(), 'gloss-mcp.mjs');
    const file = path.join(folder, `${fs.readdirSync(folder).length}.mjs`);
    await saved.saveAs(file);
    return file;
  };
  try {
    await work({context, page, panel: panelOf(page), programs, start, download});
    assert.deepEqual(problems.filter(line => !/Failed to load resource|GPU stall|WebSocket/.test(line)), []);
  } finally {
    await browser.close();
  }
}

const hello = {protocolVersion: '2025-11-25', capabilities: {}, clientInfo: {name: 'check', version: '1'}};
const data = result => {
  assert.notEqual(result.isError, true, JSON.stringify(result.content));
  return result.structuredContent;
};
const refused = (result, words) => {
  assert.equal(result.isError, true, JSON.stringify(result.structuredContent));
  assert.match(result.content[0].text, words);
};

const working = () => visit({hosted: true, width: 1600, height: 1000, at: '/#/'}, async ({context, page, panel, programs, start, download}) => {
  // A granted permission would deny all others, the one for this computer too.
  await page.evaluate(() => {
    navigator.clipboard.writeText = async text => { window.copied = text; };
  });
  await page.getByRole('main').waitFor();
  assert.equal(await panel.mark.count(), 0, 'the access is offered without a workspace');
  await page.evaluate(at => { location.hash = at; }, town.address('diner'));
  await panel.mark.click();
  assert.equal(await panel.access('Off').getAttribute('aria-checked'), 'true');
  assert.equal(programs.dialled, 0, 'a page without access connects to nothing');
  const file = await download();
  await button(page, 'Copy command').click();
  assert.match(await page.evaluate(() => window.copied), /^node .*gloss-mcp\.mjs/);

  await panel.access('Read only').click();
  await panel.says('Waiting for gloss-mcp.mjs');
  const program = start(file);
  assert.equal((await program.ask('initialize', hello)).result.serverInfo.name, 'gloss-mcp');
  await button(page, 'Try now').click();
  await panel.says('Connected');
  await look(page, 'the panel at 1600');
  await picture(page, 'panel-1600');
  // The program takes the file away from the other users of the computer.
  if (process.platform !== 'win32') assert.equal(fs.statSync(file).mode & 0o077, 0);

  // Every tool that reads.
  const names = (await program.ask('tools/list')).result.tools.map(tool => tool.name);
  assert.deepEqual(data(await program.call('gloss_project')).documents, {marker: 2, menu: 1});
  assert.equal(data(await program.call('gloss_list')).items.length, 3);
  const asked = new Set(['gloss_project', 'gloss_list']);
  for (const [name, args] of [
    ['gloss_search', {query: 'diner'}], ['gloss_read', {path: diner, at: '/anchor'}], ['gloss_schema', {kind: 'marker'}],
    ['gloss_catalog', {kind: 'items', query: 'lantern'}], ['gloss_references', {path: 'menus/hub.json'}], ['gloss_validate'], ['gloss_views'],
    ['gloss_viewport'], ['gloss_render', {path: diner, width: 320, height: 240}], ['gloss_play', {path: 'menus/hub.json'}],
  ]) {
    data(await program.call(name, args));
    asked.add(name);
  }
  const played = data(await program.call('gloss_play', {path: 'menus/hub.json', at: '/components/0'}));
  assert.deepEqual(played.steps, [{tick: 0, type: 'navigate', mode: 'push', target: 'shop'}]);
  const resource = await program.ask('resources/read', {uri: `gloss://files/${diner}`});
  assert.equal(JSON.parse(resource.result.contents[0].text).value.label, 'Diner');

  // Read only tries an edit and makes none.
  const change = (value, more = {}) => ({changes: [{path: diner, op: 'replace', at: '/label', value}], ...more});
  let {revision} = data(await program.call('gloss_project'));
  data(await program.call('gloss_edit', {revision, ...change('Cafe', {dryRun: true})}));
  refused(await program.call('gloss_edit', {revision, ...change('Cafe')}), /Edit draft/);

  await panel.access('Edit draft').click();
  await panel.says('Connected');
  await page.keyboard.press('Escape');
  data(await program.call('gloss_open', {path: diner, tab: 'properties'}));
  const label = field(page, 'Label'), scale = field(page, 'Distance scale');
  await label.waitFor();
  ({revision} = data(await program.call('gloss_edit', {revision, ...change('Cafe')})));
  await page.getByText('A program changed diner').first().waitFor();
  assert.equal(await label.inputValue(), 'Cafe');
  await town.holds(page, 'an edit is stored', 'diner', 'label', 'Cafe');
  refused(await program.call('gloss_edit', {revision: '0-0', ...change('Bar')}), /Stale revision/);
  refused(await program.call('gloss_edit', {revision, changes: [{path: diner, op: 'replace', at: '/anchor/x', value: 'far'}]}), /^Not changed\./);

  // While the person types, or leaves an expression that nobody can read, a program waits.
  await scale.fill('1 +');
  refused(await program.call('gloss_edit', {revision, ...change('Bar')}), /Finish the current editor action/);
  await scale.blur();
  refused(await program.call('gloss_edit', {revision, ...change('Bar')}), /holds a text that the document does not have/);
  assert.equal(await scale.inputValue(), '1 +');
  await scale.fill('1 + 1');
  await scale.blur();
  await label.press('ControlOrMeta+a');
  await label.pressSequentially('Night cafe');
  await label.blur();
  ({revision} = data(await program.call('gloss_project')));
  refused(await program.call('gloss_undo', {revision}), /No matching edit/);
  ({revision} = data(await program.call('gloss_edit', {revision, ...change('Bar')})));
  ({revision} = data(await program.call('gloss_undo', {revision})));
  assert.equal(await label.inputValue(), 'Night cafe', 'an undo of the program takes back what the person typed');
  ({revision} = data(await program.call('gloss_redo', {revision})));
  assert.equal(await label.inputValue(), 'Bar');
  await undo(page);
  assert.equal(await label.inputValue(), 'Night cafe', 'the person cannot take back what the program did');
  ({revision} = data(await program.call('gloss_project')));

  // A menu is made, renamed and deleted.
  ({revision} = data(await program.call('gloss_create', {revision, path: 'menus/shops/tools.json', from: 'menus/hub.json'})));
  ({revision} = data(await program.call('gloss_rename', {revision, path: sawmill, to: 'markers/mill.json'})));
  ({revision} = data(await program.call('gloss_delete', {revision, path: 'menus/shops/tools.json'})));
  assert.deepEqual(data(await program.call('gloss_list')).items.map(each => each.path).sort(), [diner, 'markers/mill.json', 'menus/hub.json']);
  for (const name of ['edit', 'open', 'undo', 'redo', 'create', 'rename', 'delete']) asked.add(`gloss_${name}`);
  assert.deepEqual([...asked].sort(), [...names].sort(), 'a tool was not asked');

  // A second page takes the access, and the first one says so.
  const other = await context.newPage();
  await other.goto(page.url());
  const second = panelOf(other);
  await second.mark.click();
  await second.access('Read only').click();
  await second.says('Connected');
  await panel.mark.click();
  await panel.says('Another page has the access');
  assert.equal(await panel.access('Off').getAttribute('aria-checked'), 'true');
  assert.equal(data(await program.call('gloss_project')).access, 'read');
  await other.close();
  await panel.access('Read only').click();
  await panel.says('Connected');

  // The client ends, and another one starts.
  assert.equal(await program.end(), 0);
  await panel.says('Waiting for gloss-mcp.mjs');
  start(file);
  await button(page, 'Try now').click();
  await panel.says('Connected');

  // A new key: the file of before is refused, a new one is not.
  await button(page, 'New key').click();
  await panel.says('Wrong key');
  start(await download());
  await button(page, 'Try now').click();
  await panel.says('Connected');

  await page.reload();
  await panel.mark.click();
  assert.equal(await panel.access('Off').getAttribute('aria-checked'), 'true', 'access is on after a reload');
});

/** The image of an answer, and how many colors it has. */
async function imageOf(page, name, result) {
  const {width, height} = data(result), image = result.content.find(each => each.type === 'image');
  assert.equal(image?.mimeType, 'image/png', `${name} has no image`);
  if (process.env.SHOTS_DIR) fs.writeFileSync(path.join(process.env.SHOTS_DIR, `mcp-${name}.png`), Buffer.from(image.data, 'base64'));
  const seen = await page.evaluate(async text => {
    const bitmap = await createImageBitmap(new Blob([Uint8Array.from(atob(text), letter => letter.charCodeAt(0))], {type: 'image/png'}));
    const context = new OffscreenCanvas(bitmap.width, bitmap.height).getContext('2d');
    context.drawImage(bitmap, 0, 0);
    const {data: pixels} = context.getImageData(0, 0, bitmap.width, bitmap.height), colors = new Set();
    for (let at = 0; at < pixels.length; at += 4) colors.add(pixels[at] << 16 | pixels[at + 1] << 8 | pixels[at + 2]);
    return {width: bitmap.width, height: bitmap.height, colors: colors.size, clear: pixels.some((value, at) => at % 4 === 3 && value < 255)};
  }, image.data);
  assert.deepEqual([seen.width, seen.height], [width, height], `${name}: the size`);
  assert.ok(!seen.clear, `${name} can be seen through`);
  assert.ok(seen.colors > 30, `${name} has ${seen.colors} colors`);
  return image.data;
}

/** Pictures of the stage on the page, and of every kind of document off it. */
const pictures = () => {
  const all = stored(everything);
  return visit({
    hosted: true, width: 1600, height: 1000, at: `/#${all.address('hub')}`, storage: all.storage('hub'),
  }, async ({page, panel, start, download}) => {
    await panel.mark.click();
    const program = start(await download());
    await panel.access('Edit draft').click();
    await panel.says('Connected');
    await page.keyboard.press('Escape');
    const render = async (name, args) => {
      const result = await program.call('gloss_render', args), answer = data(result);
      if (process.env.SHOTS_DIR) console.log(name, JSON.stringify({...answer, png: undefined}));
      return answer.nothing ? answer.nothing : imageOf(page, name, result);
    };
    const documents = data(await program.call('gloss_list', {limit: 200})).items;
    await panel.mark.focus();
    const state = () => page.evaluate(() => ({
      address: location.href, title: document.title, focus: document.activeElement.ariaLabel, copied: window.copied,
      stored: {...localStorage}, session: {...sessionStorage}, canvases: document.querySelectorAll('canvas').length,
    }));
    await page.waitForTimeout(1000);
    const before = await state();
    const drawn = new Map();
    for (const each of documents) drawn.set(each.path, await render(each.path.replaceAll('/', '-').replace('.json', ''), {path: each.path}));
    for (const [name, args] of Object.entries({
      play: {path: 'menus/hub.json', tab: 'play'}, around: {path: 'menus/hub.json', tab: 'play', turn: 60, tilt: 30},
      player: {path: 'menus/hub.json', tab: 'play', player: true}, night: {path: 'menus/hub.json', tab: 'play', time: 18000, width: 640, height: 640},
      near: {path: 'menus/hub.json', zoom: 2}, sign: {path: 'holograms/welcome.json', player: true},
      chest: {path: 'inventories/chest.json', tab: 'play'}, card: {path: 'previews/furnace.json', tab: 'play'},
      largest: {path: 'holograms/welcome.json', width: 1920, height: 1080},
    })) drawn.set(name, await render(name, args));
    assert.equal(drawn.get('menus/hub.json'), await render('again', {path: 'menus/hub.json'}), 'the same picture is another one');
    assert.equal(new Set(drawn.values()).size, drawn.size, 'two pictures are the same');
    assert.deepEqual(await state(), before, 'a picture changed the page');
    for (const [name, args] of Object.entries({
      menu: {path: 'menus/hub.json', tab: 'design'}, window: {path: documents.find(each => each.kind === 'motd').path}, world: {view: 'world'},
    })) {
      data(await program.call('gloss_open', args));
      await page.getByRole('main').locator('canvas').first().waitFor();
      await page.waitForTimeout(2500);
      if (process.env.SHOTS_DIR) await page.screenshot({path: path.join(process.env.SHOTS_DIR, `mcp-page-${name}.png`)});
      await imageOf(page, `viewport-${name}`, await program.call('gloss_viewport'));
    }
  });
};

/** With a server: a program changes documents, and only Publish sends them. */
const paired = async () => {
  const server = glossServer({marker: {diner: place}});
  await visit({
    hosted: true, width: 1600, height: 1000, at: '/#/pair', api: server.api, socket: server.socket, storage: {'gloss.mode': 'advanced'},
  }, async ({page, panel, start, download}) => {
    await field(page, 'Pairing link').fill(server.code);
    await page.getByText('Twin Peaks').first().waitFor();
    await button(page, 'Pair').click();
    await page.waitForFunction(() => location.hash.includes('/server/'));
    await panel.mark.click();
    const program = start(await download());
    await panel.access('Edit draft').click();
    await panel.says('Connected');
    let project;
    for (let time = 0; time < 50 && !project?.documents.marker; time++) {
      project = data(await program.call('gloss_project'));
      if (project.unread) await page.waitForTimeout(100);
    }
    assert.ok(!JSON.stringify(project).includes('play.example.net'), 'an address of the server is told');
    data(await program.call('gloss_edit', {revision: project.revision, changes: [{path: diner, op: 'replace', at: '/label', value: 'Cafe'}]}));
    assert.equal(data(await program.call('gloss_project')).server.waitsForPublish, 1);
    await page.waitForTimeout(1000);
    assert.deepEqual(server.published, [], 'a program sent something to the server');
    assert.equal(server.json('marker', 'diner').label, 'Diner');
    await picture(page, 'paired');
    await page.keyboard.press('Escape');

    // Another workspace does not take the access along.
    await page.evaluate(() => { location.hash = '/'; });
    await page.waitForFunction(() => !document.querySelector('footer [aria-label^="Agent access"]'));
    refused(await program.call('gloss_project'), /Agent access|No workspace|off/i);
  });
};

const blocked = () => visit({hosted: true}, async ({context, page, panel, programs}) => {
  await context.addInitScript(() => {
    const ask = navigator.permissions.query.bind(navigator.permissions);
    navigator.permissions.query = wanted => {
      if (wanted.name !== 'loopback-network') return ask(wanted);
      window.reach ??= Object.assign(new EventTarget(), {state: 'denied'});
      return Promise.resolve(window.reach);
    };
  });
  await page.reload();
  await panel.mark.click();
  await panel.access('Read only').click();
  await panel.says('Blocked by the browser');
  await page.getByText('Allow access to apps on this device').waitFor();
  assert.equal(programs.dialled, 0, 'a page that is blocked tries nothing');
  await page.evaluate(() => {
    window.reach.state = 'granted';
    window.reach.dispatchEvent(new Event('change'));
  });
  await panel.says('Waiting for gloss-mcp.mjs');
  assert.equal(programs.dialled, 1);
});

const disk = () => visit({width: 390, height: 844, coarse: true}, async ({page, panel, start, download}) => {
  await panel.mark.click();
  await page.getByRole('dialog', {name: 'Agent access (MCP)'}).waitFor();
  const program = start(await download());
  await panel.access('Read only').click();
  await panel.says('Connected');
  assert.equal(data(await program.call('gloss_project')).documents.marker, 2);
  await look(page, 'the panel at 390');
  await picture(page, 'panel-390');
});

const parts = {working, pictures, paired, blocked, disk};

(async () => {
  ({Program} = await import(pathToFileURL(path.join(__dirname, '../../mcp_link/program/test/process.mjs')).href));
  const only = process.argv[2];
  if (only && !parts[only]) throw new Error(`No part ${only}`);
  for (const [name, part] of Object.entries(parts)) {
    if (only && only !== name) continue;
    try {
      await part();
    } catch (error) {
      fault(name, error.stack);
    }
  }
})().finally(async () => {
  await Promise.all([...running].map(program => program.end()));
  fs.rmSync(folder, {recursive: true, force: true});
  finish('mcp');
});

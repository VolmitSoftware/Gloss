// What `film.cjs` films: for each clip the document that is open, what a hand
// does with it, and what the document says afterwards.
const assert = require('assert/strict');
const fs = require('fs');
const path = require('path');
const {glossServer} = require('./gloss.cjs');
const {field} = require('./hand.cjs');
const {stored} = require('./stored.cjs');

const fixture = name => JSON.parse(fs.readFileSync(path.resolve(__dirname, '../app/test/demo/fixtures', `${name}.json`), 'utf8'));

// A scene in one document. `values` are what the file has at the end, by
// their paths, and `others` the documents beside it.
function scene(kind, name, act, values = {}, others = {}) {
  const title = 'my-' + name, held = stored({[title]: [kind, fixture(name)], ...others});
  return {
    at: `/#${held.address(title)}`, storage: held.storage(title), act,
    after: async (page, where) => {
      for (const [place, value] of Object.entries(values)) await held.holds(page, where, title, place, value);
    },
  };
}

const row = (page, name) => page.getByRole('group', {name: 'Contents'}).getByRole('button', {name, exact: true}).first();
const part = async (hand, name) => {
  const contents = hand.page.getByRole('tab', {name: 'Contents'}).first();
  if (await contents.getAttribute('aria-selected') !== 'true') await hand.press(contents);
  await hand.press(row(hand.page, name));
};
// Opens a line of a list and writes it.
const line = async (hand, number, text) => {
  await hand.press(hand.page.getByRole('button', {name: new RegExp(`^${number}\\. `)}).first());
  await hand.write(`Line ${number}`, text);
};
const dialog = page => page.locator('dialog[open]').last();

// What a stage names, such as a component of the menu in Play.
const shown = (hand, name) => hand.page.locator('#stage').getByRole('button', {name, exact: typeof name === 'string'}).first();
// A place on the picture, from 0 to 1.
async function spot(hand, across, down) {
  const box = await hand.page.locator('#stage').getByRole('application').last().boundingBox();
  return {x: box.x + box.width * across, y: box.y + box.height * down};
}
async function hold(hand, key, ms) {
  await hand.page.keyboard.down(key);
  await hand.rest(ms);
  await hand.page.keyboard.up(key);
  await hand.rest(500);
}

// The images of the glyph fixture, a letter for each pixel.
const glyphColors = {o: '#8a5200', y: '#ffd83d', w: '#fff6c2', d: '#d99a1c', f: '#c9d1d9', s: '#7c8894', b: '#55b7ff'};
const glyphImages = {
  'coin.png': ['..oooo..', '.oywyyo.', 'oywydyyo', 'oyyydyyo', 'oyyydydo', 'oyyydydo', '.oyyddo.', '..oooo..'],
  'frame.png': ['ffffffff', 'f......s', 'f......s', 'f......s', 'f......s', 'f......s', 'f......s', 'fsssssss'],
  'near.png': ['...bb...', '..bwwb..', '.bwwwwb.', 'bwwwwwwb', 'bwwwwwwb', '.bwwwwb.', '..bwwb..', '...bb...'],
};
// Runs in the page and answers the PNG.
function drawn([rows, colors]) {
  const canvas = Object.assign(document.createElement('canvas'), {width: rows[0].length, height: rows.length}), brush = canvas.getContext('2d');
  rows.forEach((row, y) => [...row].forEach((letter, x) => {
    if (letter === '.') return;
    brush.fillStyle = colors[letter];
    brush.fillRect(x, y, 1, 1);
  }));
  return canvas.toDataURL('image/png').split(',')[1];
}

const market = {
  scoreboard: {lobby: fixture('scoreboard')}, hologram: {showcase: fixture('hologram')}, menu: {shop: fixture('menu-shop')},
};
const server = glossServer(market);

module.exports = {
  scoreboard: scene('scoreboard', 'scoreboard', async hand => {
    await part(hand, 'Default');
    await hand.write('Title', '&6&lMarket Board');
    await line(hand, 2, '&7Coins: &a256');
  }, {'presentation/title': '&6&lMarket Board', 'presentation/lines/1': '&7Coins: &a256'}),

  hologram: scene('hologram', 'hologram', async hand => {
    await line(hand, 1, '&6&lMarket Hall');
    await hand.heading(/^\W*Display style/);
  }, {'lines/0': '&6&lMarket Hall'}),

  animation: scene('animation', 'animation', async hand => {
    await hand.write('Frame interval', '750');
    await hand.choose('Mode', 'Ping-pong');
    await line(hand, 2, '&aMarket');
  }, {frameIntervalMs: 750, mode: 'ascend_descend', 'frames/1': '&aMarket'}),

  surface: scene('surface', 'surface', async hand => {
    await part(hand, 'Default');
    await hand.write('Text', '&6Market opens in &f5 minutes');
    await hand.heading(/^\W*Placement/);
    await hand.choose('Compositor lane', /notice/i);
  }, {'presentation/text': '&6Market opens in &f5 minutes', 'presentation/priority': 'notice'}),

  motd: scene('motd', 'motd', async hand => {
    await part(hand, 'Entry 1');
    await line(hand, 1, '&6&lMarket Server');
    await hand.write('Weight', '3');
  }, {'entries/0/lines/0': '&6&lMarket Server', 'entries/0/weight': 3}),

  connections: scene('connections', 'connections', async hand => {
    await part(hand, 'Join');
    await hand.write('Text', '&aWelcome, &f{{ subject.name }}');
  }, {'join/presentation/text': '&aWelcome, &f{{ subject.name }}'}),

  channel: scene('channel', 'channel', async hand => {
    await hand.write('Normal message format', '&6[Market] &f{{ sender.name }}&8: &f{{ message }}');
    await hand.heading(/^\W*Item links/);
    await hand.write('Item text', '&b[{{ item.name }}]{{ item.countSuffix }}');
  }, {format: '&6[Market] &f{{ sender.name }}&8: &f{{ message }}'}),

  emoji: scene('emoji', 'emoji', async hand => {
    await hand.write('Trigger', ':heart:');
    await hand.write('Glyph', 'U+2764;');
  }, {trigger: ':heart:', emoji: 'U+2764;'}),

  'bubble-style': scene('bubbleStyle', 'bubble-style', async hand => {
    await hand.write('Prefix', '&b');
    await hand.write('Word wrap', '24');
    await hand.write('Lifetime', '6000');
  }, {prefix: '&b', wordWrapChars: 24, maxAliveMs: 6000}),

  'damage-indicators': scene('damageIndicators', 'damage-indicators', async hand => {
    await hand.write('Decimal places', '1');
    await part(hand, 'Damage');
    await hand.write('Text format', '&6-{amount}');
    await hand.press(await spot(hand, .5, .6));
    await hand.press(await spot(hand, .5, .6), {button: 'right'});
    await part(hand, 'Healing');
  }, {'limits/decimals': 1, 'damage/presentation/format': '&6-{amount}'}),

  'entity-overlays': scene('entityOverlays', 'entity-overlays', async hand => {
    await hand.write('Health segments', '12');
    for (let time = 0; time < 3; time++) await hand.press(await spot(hand, .5, .6));
  }, {healthSegments: 12}),

  tablist: scene('tablist', 'tablist', async hand => {
    await hand.press('Default');
    await hand.write('Header', '&6&lMarket Players');
    await hand.write('Footer', '&7Trade and explore');
  }, {'headerFooter/presentation/header': '&6&lMarket Players', 'headerFooter/presentation/footer': '&7Trade and explore'}),

  inventory: scene('inventory', 'inventory', async hand => {
    await hand.write('Title', '&6Market Stock');
    await hand.choose('Resolution', /9\D6/);
  }, {title: '&6Market Stock', resolution: '9x6'}),

  nameplate: scene('nameplate', 'nameplate', async hand => {
    await part(hand, 'Default');
    await line(hand, 1, '&6{{ subject.name }}');
  }, {'presentation/lines/0/text': '&6{{ subject.name }}'}),

  nametag: scene('nametag', 'nametag', async hand => {
    await part(hand, 'staff');
    await hand.write('Prefix', '&c[Market Staff] ');
  }, {'variants/0/presentation/prefix': '&c[Market Staff] '}),

  marker: scene('marker', 'marker', async hand => {
    await hand.write('Label', '&6Market Square');
    await hand.write('Hide within', '8');
  }, {label: '&6Market Square', hideWithin: 8}),

  waypoint: scene('waypoint', 'waypoint', async hand => {
    await hand.press(hand.page.getByRole('radiogroup', {name: 'Type'}).getByRole('radio', {name: 'Player', exact: true}));
    await hand.write('Player name', 'Trader');
    await hand.write('Style', 'bowtie');
  }, {'anchor/player': 'Trader', style: 'bowtie'}),

  names: scene('names', 'names', hand => hand.write('stone', 'Market Stone'), {'materials/stone': 'Market Stone'}),

  strings: scene('strings', 'strings', async hand => {
    await hand.write('Fallback', 'en_GB');
    await hand.write('shop', 'Market Hall');
  }, {fallback: 'en_GB', 'entries/shop': 'Market Hall'}),

  'menu-slider': scene('menu', 'menu-forms', async hand => {
    await part(hand, 'amount');
    await hand.write('Label', '&aOrder size: {{session.amount}}');
    await hand.write('Step', '2');
    await hand.tab('Play');
    await hand.press(shown(hand, /^Order size/));
    await hand.press(shown(hand, /^Order size/), {button: 'right'});
  }, {'components/2/data/label': '&aOrder size: {{session.amount}}', 'components/2/data/step': 2}),

  'menu-list': scene('menu', 'menu-forms', async hand => {
    await part(hand, 'stock');
    await hand.write('Source expression', "['Oak', 'Birch', 'Cherry']");
    await hand.write('Page size', '2');
    await hand.tab('Play');
    await hand.press(shown(hand, 'Birch'));
  }, {'components/4/data/source': "['Oak', 'Birch', 'Cherry']", 'components/4/data/pageSize': 2}),

  'menu-field': scene('menu', 'menu-forms', async hand => {
    await part(hand, 'name');
    await hand.write('Label', '&bCustomer: {{session.name}}');
    await hand.tab('Play');
    await hand.press(shown(hand, /^Customer/));
    await hand.key('ControlOrMeta+a');
    await hand.page.keyboard.type('Trader', {delay: 60});
    await hand.press(hand.page.locator('#hud-anvil-result-0'));
  }, {'components/3/data/label': '&bCustomer: {{session.name}}'}),

  'menu-tabs': scene('menu', 'menu-forms', async hand => {
    await part(hand, 'pages');
    await hand.press(hand.page.getByRole('button', {name: /^2\. /}).first());
    await hand.write('Label', '&bSupport');
    await hand.write('Spacing', '2');
    await hand.tab('Play');
    await hand.press(shown(hand, 'Support'));
  }, {'components/1/data/tabs/1/label': '&bSupport', 'components/1/data/spacing': 2}),

  'menu-shop': scene('menu', 'menu-shop', async hand => {
    await part(hand, 'title');
    await hand.write('Text', '&6&lMarket Hall');
    await part(hand, 'sword');
    await hand.tab('Play');
    await hand.press(shown(hand, 'sword'));
    await hand.press(shown(hand, 'apple'));
  }, {'components/0/data/icon/text': '&6&lMarket Hall'}),

  'menu-toggle': scene('menu', 'menu-settings', async hand => {
    await part(hand, 'flight');
    await hand.tab('Play');
    await hand.press(shown(hand, /Flight$/));
    await hand.press(shown(hand, /Flight$/));
  }, {'components/1/data/type': 'toggle'}),

  'hologram-mixed': scene('hologram', 'hologram-mixed', async hand => {
    await line(hand, 1, '&6Market displays');
    await hand.press(hand.page.getByRole('button', {name: /^4\. /}).first());
    await hand.write('Block', 'minecraft:emerald_block');
  }, {'lines/0': '&6Market displays', 'lines/3/block': 'minecraft:emerald_block'}),

  'container-preview': scene('containerPreview', 'container-preview', async hand => {
    await hand.write('Show condition', 'true');
    await hand.heading(/^\W*Settings/);
    await hand.write('Scale', '0.85');
    await hand.tab('Play');
    await hand.press(shown(hand, /^Slot 1/));
    await hand.press(shown(hand, /^Slot 1/));
    await hand.press(await spot(hand, .5, .32));
    await hand.rest(1500);
  }, {scale: 0.85}),

  'real-drops': scene('realDrops', 'real-drops', async hand => {
    await hand.heading(/^\W*Size/);
    await hand.write('Default items', '0.6');
    await hand.heading(/^\W*Labels/);
    await hand.write('Format', '&e{count}x {type}');
  }, {'presentation/scale/defaultScale': 0.6, 'presentation/labels/format': '&e{count}x {type}'}),

  'world-panel': scene('menu', 'menu-flow', async hand => {
    await hand.press('New document');
    await hand.press(dialog(hand.page).getByRole('button', {name: /Flow map/}).first());
    await hand.press(dialog(hand.page).getByRole('button', {name: /Blank/}).first());
    await part(hand, 'Not set up');
    await hand.write('Panel id', 'market-panel');
    await hand.write('World UUID', '00000000-0000-4000-8000-000000000001');
    await hand.press('Create world panel');
    await row(hand.page, 'market-panel').waitFor();
  }, {}, {'my-menu': ['menu', fixture('menu')]}),

  'project-workflow': scene('menu', 'menu-shop', async hand => {
    await part(hand, 'title');
    await hand.write('Text', '&6&lMarket Studio');
    await hand.key('ControlOrMeta+z');
    await hand.key('ControlOrMeta+Shift+z');
    for (const tab of ['Code', 'Properties', 'Play', 'Design']) {
      await hand.tab(tab);
      await hand.rest(1400);
    }
  }, {'components/0/data/icon/text': '&6&lMarket Studio'}),

  'seeded-randomizer': scene('menu', 'menu-shop', async hand => {
    for (let time = 0; time < 2; time++) {
      await hand.press('New document');
      await hand.write(field(dialog(hand.page), 'Seed'), '1234');
      await hand.press(dialog(hand.page).getByRole('button', {name: /Random/}).first());
      await hand.rest(1500);
    }
  }),

  'image-library': scene('menu', 'menu-shop', async hand => {
    const choosing = hand.page.waitForEvent('filechooser');
    await hand.press('Images');
    await hand.press(dialog(hand.page).getByRole('button', {name: 'Upload', exact: true}));
    await (await choosing).setFiles(path.resolve(__dirname, '../web/web/assets/brand/favicon-16x16.png'));
    await dialog(hand.page).getByText('favicon-16x16.png').first().waitFor();
    await hand.rest(1500);
  }),

  world: {
    at: '/',
    before: async hand => {
      await hand.page.getByRole('button', {name: 'Open the example set'}).first().click();
      await hand.page.getByText('What you see').first().waitFor();
      await hand.rest(4000);
    },
    act: async hand => {
      await hand.press(await spot(hand, .5, .92));
      await hold(hand, 'w', 450);
      await hold(hand, 'ArrowRight', 300);
      await hold(hand, 'ArrowLeft', 300);
      await hand.key('t');
      await hand.page.keyboard.type('hello :heart:', {delay: 60});
      await hand.key('Enter');
      await hand.key('/');
      await hand.rest(1500);
      await hand.key('Escape');
      await hold(hand, 'Tab', 1500);
      // To the meadow, so that nothing stands behind the menu.
      await hold(hand, 'ArrowRight', 1100);
      // The second one of the list belongs to the menu "catalog".
      await hand.press(hand.page.getByRole('button', {name: 'Open', exact: true}).nth(1));
      await hand.rest(1500);
    },
  },

  // The fixture asks for a permission that the sample lacks, so this one is its own.
  behavior: (() => {
    const title = 'my-greeter', held = stored({[title]: ['behavior', {
      schemaVersion: 2, revision: 1, on: [
        {trigger: 'chat', pattern: '^hello$', do: [{type: 'message', message: '&aWelcome to the market, {{ player.name }}'}]},
        {trigger: 'block_break', do: [{type: 'actionbar', text: '&eThe wall is protected'}]},
      ],
    }]});
    return {
      at: `/#${held.address(title)}`, storage: held.storage(title),
      act: async hand => {
        await hand.press(await spot(hand, .5, .85));
        await hand.key('t');
        await hand.page.keyboard.type('hello', {delay: 60});
        await hand.page.waitForTimeout(400);
        await hand.key('Enter');
        await hand.rest(1200);
        await hand.press('Run');
        await hand.press(hand.page.getByRole('menuitem').nth(1));
      },
    };
  })(),

  leaderboard: scene('leaderboard', 'leaderboard', async hand => {
    await hand.write('Rows', '5');
    await hand.press(shown(hand, /^3\. /));
    await hand.press(shown(hand, /^2\. /));
  }),

  glyph: {
    ...scene('glyph', 'glyph', async hand => {
      await hand.press(shown(hand, 'coin'));
      await hand.key('Enter');
      await hand.press(shown(hand, 'Without pack'));
      await hand.rest(1200);
    }),
    before: async ({page}) => {
      const files = [];
      for (const [name, rows] of Object.entries(glyphImages)) {
        files.push({name, mimeType: 'image/png', buffer: Buffer.from(await page.evaluate(drawn, [rows, glyphColors]), 'base64')});
      }
      await page.getByRole('button', {name: 'Images', exact: true}).first().click();
      const choosing = page.waitForEvent('filechooser');
      await dialog(page).getByRole('button', {name: 'Upload', exact: true}).click();
      await (await choosing).setFiles(files);
      await dialog(page).getByText('near.png').first().waitFor();
      await page.keyboard.press('Escape');
      await page.waitForTimeout(400);
      // The button would show its tip.
      await page.evaluate(() => document.activeElement?.blur());
      // The notice goes.
      await page.waitForTimeout(6500);
    },
  },

  'live-sync': {
    at: '/#/pair', api: server.api, socket: server.socket,
    before: async ({page}) => {
      await field(page, 'Pairing link').fill(server.code);
      await page.getByRole('button', {name: 'Pair', exact: true}).click();
      await page.waitForURL(/\/server\//);
      await page.getByRole('button', {name: 'showcase', exact: true}).first().click();
    },
    act: async hand => {
      await line(hand, 1, '&6Open all day');
      await hand.press(hand.page.getByRole('button').filter({hasText: /Publish\s*1/}).first());
      await hand.page.getByText('Published').first().waitFor();
    },
    after: async () => assert.equal(server.json('hologram', 'showcase').lines[0], '&6Open all day'),
  },
};

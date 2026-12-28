// One document of each kind that shows a container, a map or shared values,
// with enough in it to see its lists and its looks. The cards and the chest
// are the ones that Gloss ships.
const fs = require('fs');
const path = require('path');

const fixtures = path.resolve(__dirname, '../../app/test/fixtures');
const shipped = path.resolve(__dirname, '../../../src/main/resources/defaults');
const read = file => JSON.parse(fs.readFileSync(file, 'utf8'));

const furnace = read(path.join(fixtures, 'previews/furnace.json'));
const brewing = read(path.join(fixtures, 'previews/brewing_stand.json'));

const chest = {
  ...read(path.join(shipped, 'inventories/example.json')),
  show: 'true',
  variants: [
    {id: 'night', priority: 10, when: "viewer.world == 'world_nether'", presentation: {title: '&4Night market', slots: {13: {type: 'decoration', icon: {type: 'item', item: 'minecraft:lantern', name: '&6Lantern'}}}}},
  ],
};

const text = words => ({type: 'text', text: words});
const button = (id, x, y, words, target) => ({
  id, offset: [x, y, 0],
  data: {type: 'button', highlightModifier: 0.08, icon: text(words), actions: target ? [{type: 'navigate', mode: 'push', target}] : [{type: 'close'}]},
});
const menu = components => ({
  offset: [0, 1.7, 2.5], lockPosition: false, followPlayer: false, maxDistance: 8, closeOnDeath: true, closeOnTeleport: true, components,
});
const menus = {
  hub: menu([button('shop', -1, 0.5, '&eShop', 'shop'), button('warps', 0, 0.5, '&bWarps', 'warps'), button('rules', 1, 0.5, '&7Rules', 'rules')]),
  shop: menu([button('back', -1, 0, '&7Back', 'hub'), button('food', 0, 0.5, '&6Food', 'shop-food')]),
  'shop-food': menu([button('back', 0, 0, '&7Back', 'shop')]),
  warps: menu([button('back', 0, 0, '&7Back', 'hub'), button('mine', 1, 0, '&8Mine', 'gone')]),
  rules: menu([button('close', 0, 0, '&cClose')]),
  attic: menu([button('close', 0, 0, '&cClose')]),
};

const flow = {
  schemaVersion: 2, revision: 1, view: 'canvas', scopeFolderId: null, positions: {}, runtimeBoardId: 'spawn',
  runtimeBoard: {
    schemaVersion: 1, revision: 3, id: 'spawn', uuid: '4e6cbb27-4ac8-43a6-8c5f-0f3a6c6f7f10', rootMenuId: 'hub',
    transform: {worldKey: 'minecraft:overworld', worldUuid: '1b671a64-40d5-491e-99b0-da01ff1f3341', x: 12.5, y: 71, z: -8.25, yaw: 90, pitch: 0, roll: 0, scale: 1.5},
    follow: {mode: 'none', targetPlayerUuid: null, rotation: 'fixed'},
    visibility: {mode: 'public', viewPermission: null, interactPermission: null, viewRange: 32, interactionRange: 5},
    show: true,
  },
  syncMenuIds: [], syncImagePaths: [],
};

// A flow map that is not on the server yet.
const draft = {...flow, runtimeBoardId: null, runtimeBoard: null};

const animation = {
  schemaVersion: 1, revision: 2, mode: 'ascend_descend', frameIntervalMs: 120,
  frames: ['&c&lT&6&lwin Peaks', '&6&lT&c&lw&6&lin Peaks', '&6&lTw&c&li&6&ln Peaks', '&6&lTwi&c&ln&6&l Peaks', '&6&lTwin &c&lP&6&leaks', '&6&lTwin P&c&le&6&laks', '&6&lTwin Pe&c&la&6&lks'],
};

const strings = {
  schemaVersion: 1, revision: 1, locale: 'en_US', fallback: '',
  entries: Object.fromEntries([['welcome', '&6Welcome, {{ player.name }}'], ['goodbye', '&7See you soon'],
    ...['shop', 'warps', 'rules', 'market', 'mine', 'arena', 'vote', 'rank', 'coins', 'kills', 'deaths', 'streak'].map(key => [`menu.${key}`, `&f${key[0].toUpperCase()}${key.slice(1)}`])]),
};
const names = {
  schemaVersion: 1, revision: 1, materials: {diamond_sword: '&bBlade', oak_log: 'Oak'}, entities: {zombie: '&2Walker'}, worlds: {world: 'Overworld', mines: '&8Mines'},
  gameModes: {creative: 'Builder'}, dimensions: {overworld: 'Overworld', the_nether: 'The Nether', the_end: 'The End'}, damageCauses: {fall: 'fell'}, effects: {speed: 'Haste'}, groups: {admin: '&cAdmin'},
};

const glyph = {
  schemaVersion: 1, revision: 17, namespace: 'trails', font: 'icons', kept: true,
  glyphs: [
    {id: 'coin', image: 'coin.png', height: 8, ascent: 7, frames: 1, fallback: 'C'},
    {id: 'gem', image: 'gem.png', height: 16, ascent: 12, frames: 4, fallback: '&bG', emoji: ':gem:'},
  ],
  overlays: [{id: 'frame', image: 'frame.png', height: 8, ascent: 7, anchor: 'bottom'}],
  space: {enabled: true, range: [-16, 32]},
  waypointStyles: [{id: 'quest', nearDistance: 8, farDistance: 80, sprites: [{id: 'near', image: 'near.png'}, {id: 'far', image: 'far.png'}]}],
};

const behavior = {
  schemaVersion: 2, revision: 19, enabled: true, matching: {maxInputCharacters: 4096},
  on: [
    {trigger: 'chat', pattern: '^hello$', permission: 'example.greeting', do: [{type: 'sequence', steps: [{type: 'message', message: '&aWelcome'}]}]},
    {trigger: 'join', do: [{type: 'if', when: 'true', then: [{type: 'addState', key: 'visits', value: '1'}], else: []}]},
    {trigger: 'interval', everyTicks: 1200, scope: 'global', do: [{type: 'message', message: '&7Vote for us'}]},
  ],
  state: {visits: {scope: 'player', type: 'number', default: 0}, 'market.open': {scope: 'global', type: 'boolean', default: true}},
};

const presets = {
  schemaVersion: 1, revision: 27,
  defaults: {boards: {select: {priority: 5}, presentation: {title: '&6&lTwin Peaks'}}, names: {materials: {stone: 'Rock'}}},
  presets: {
    boards: {
      base: {values: {presentation: {lines: ['&7Coins: &e128', '&7Market open'], hideNumbers: true}}},
      event: {extends: 'base', values: {presentation: {title: '&c&lThe event'}}},
    },
    behaviors: {welcome: {values: {enabled: false}}},
  },
};

const documents = {
  furnace: ['containerPreview', furnace], brewing: ['containerPreview', brewing], chest: ['inventory', chest], flow: ['panel', flow], draft: ['panel', draft],
  sweep: ['animation', animation], en_us: ['strings', strings], names: ['names', names], icons: ['glyph', glyph],
  greeting: ['behavior', behavior], presets: ['presets', presets],
  ...Object.fromEntries(Object.entries(menus).map(([name, json]) => [name, ['menu', json]])),
};

module.exports = documents;

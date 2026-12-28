// A behaviour with a dialog, a hologram and a marker, each with keys that the
// editor does not know.
const buy = {label: '&aBuy', tooltip: 'Costs 5', width: 120, actions: [{type: 'command', command: 'buy {{ input.amount }}', source: 'server', 'x-note': 1}]};
const documents = {
  rules: ['behavior', {
    schemaVersion: 2, revision: 3, 'x-note': {keep: [1, null, 'two']}, enabled: true, allowServerCommands: true,
    matching: {syntax: 're2', maxNestingDepth: 32, 'x-note': true},
    state: {visits: {scope: 'player', type: 'number', default: 0, 'x-note': 'state'}},
    on: [
      {trigger: 'chat', pattern: '^hello$', 'x-note': 'trigger', do: [{type: 'sequence', steps: [{type: 'message', message: 'Welcome', atTicks: 5}]}]},
      {trigger: 'join', when: 'viewer.op', 'x-note': 'join', do: [{type: 'addState', key: 'visits', value: '1', 'x-note': 'step'}]},
      {trigger: 'command', name: 'shop', do: [{
        type: 'dialog', kind: 'multi_action', title: 'Shop', escape: true, timeoutTicks: 1200, 'x-note': 'form',
        body: [{text: 'Pick one', width: 200}],
        inputs: [{type: 'number_range', key: 'amount', label: 'Amount', start: 1, end: 64, step: 1, 'x-note': 'input'}],
        buttons: [buy, {label: 'Close', actions: []}],
        unsupported: [{type: 'message', message: 'Update your game'}],
      }]},
    ],
  }],
  board: ['hologram', {
    schemaVersion: 3, revision: 1, anchor: {world: 'world', position: [0, 64, 0]}, 'x-note': 'board',
    lines: ['&6Market', '&7Trade here', '&aOpen'], style: {billboard: 'center', backgroundArgb: '#40000000', 'x-note': 2},
  }],
  pin: ['marker', {
    schemaVersion: 1, revision: 1, anchor: {world: 'world', x: 0, y: 64, z: 0}, label: 'Shop', color: '#FFAA00',
    beam: {enabled: true, material: 'minecraft:stone', height: 48, width: 0.25},
  }],
};

module.exports = documents;

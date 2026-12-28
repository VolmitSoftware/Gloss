// One document of each kind that stands in the world, from the fixtures, with
// what they lack: a box, items among the lines, a beam, a thrown stack.
const fs = require('fs');
const path = require('path');

const fixture = name => JSON.parse(fs.readFileSync(path.resolve(__dirname, '../../app/test/demo/fixtures', `${name}.json`), 'utf8'));
const {pages, ...hologram} = fixture('hologram');
const marker = fixture('marker');
const drops = fixture('real-drops');
const kinds = {
  hologram: {
    ...hologram,
    lines: [
      '<gradient:#FFAA00:#FF55FF>Welcome to Twin Peaks</gradient>',
      {item: {type: 'item', item: 'diamond_sword', count: 1}, scale: 1.2},
      '&7{{ player.name }}, the diner is open',
      {text: '&fPie of the day: &dCherry', scale: 0.7},
    ],
    box: {enabled: true, padding: 6, borderWidth: 1, backgroundArgb: '#B31B1B22', borderArgb: '#FFFFAA00'},
    variants: [{id: 'night', priority: 0, when: "viewer.world == 'world_nether'", presentation: {box: {enabled: false}}}],
  },
  marker: {
    ...marker, label: '&6Sawmill &7{{ round(marker.distance) }}m', distanceScale: 'marker.distance / 24',
    icon: {type: 'item', item: 'compass', count: 1}, beam: {...marker.beam, enabled: true, height: 48}, hideWithin: 4, maxDistance: 256,
  },
  waypoint: fixture('waypoint'),
  damageIndicators: fixture('damage-indicators'),
  realDrops: {
    ...drops,
    presentation: {
      ...drops.presentation,
      animation: {
        enabled: true,
        profiles: [{
          id: 'spin', priority: 0, materials: ['*'],
          clips: [{trigger: 'SPAWN', durationTicks: 40, loop: false, tracks: [{target: 'ROTATION_Y', blend: 'ADD', keyframes: [{tick: 0, value: 0, easing: 'LINEAR'}, {tick: 40, value: 360, easing: 'LINEAR'}]}]}],
        }],
      },
    },
  },
  entityOverlays: fixture('entity-overlays'),
  nameplate: fixture('nameplate'),
  nametag: fixture('nametag'),
};
const names = {
  hologram: 'Welcome', marker: 'Sawmill', waypoint: 'Diner', damageIndicators: 'Hits', realDrops: 'Drops',
  entityOverlays: 'Mobs', nameplate: 'Staff', nametag: 'Ranks',
};

module.exports = Object.fromEntries(Object.entries(kinds).map(([kind, json]) => [kind, [kind, json, names[kind]]]));

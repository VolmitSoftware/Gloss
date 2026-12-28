// One document of each kind on the screen of the game, with enough in it to
// see its lists, looks and events.
const look = (id, when, presentation, priority = 10) => ({id, priority, when, presentation});

const scoreboard = {
  schemaVersion: 2, revision: 4, show: true, select: {priority: 0, when: 'true'},
  presentation: {
    title: '&6&lTwin Peaks', hideNumbers: false,
    lines: ['&fWelcome, {{ player.name }}', '&7Coins: &e128'],
    layout: {
      sections: {
        stats: ['&7Kills: &f12', '&7Deaths: &f3', {text: '&7Rank', value: '&6Guard'}],
        links: ['&8map.example.net'],
      },
      pages: [
        {id: 'overview', durationTicks: 100, lines: ['&fWelcome, {{ player.name }}', '', {section: 'stats'}, '', {section: 'links'}]},
        {id: 'market', title: '&b&lMarket', durationTicks: 60, lines: ['&7Coins: &e128', '&7Stalls open: &a7', {section: 'links'}]},
      ],
    },
  },
  variants: [
    look('nether', "viewer.world == 'world_nether'", {title: '&c&lNether', lines: ['&7Stay close to the portal'], hideNumbers: true}),
    look('hurt', 'viewer.healthPercent <= 25', {title: '&4&lCareful', lines: ['&cHealth {{ player.health }}'], hideNumbers: false}, 20),
  ],
};

const cell = (column, row, text, skin) => ({column, row, text, ...skin ? {skin} : {}});
const tablist = {
  schemaVersion: 3, revision: 2, show: true,
  headerFooter: {
    enabled: true, show: true,
    presentation: {header: '&6&lTwin Peaks\n&7Season 4', footer: '&7map.example.net'},
    variants: [look('nether', "viewer.world == 'world_nether'", {header: '&c&lNether', footer: '&7Stay close'})],
  },
  listNames: {
    enabled: true, show: true, presentation: {format: '$player'},
    variants: [look('operator', 'subject.op', {format: '&6$player'}, 100)],
  },
  layout: {
    enabled: true, show: true, entries: 60,
    slots: [cell(0, 0, '&6&lServer', 'gold'), cell(0, 1, '&7Season 4'), cell(1, 0, '&b&lGuards', 'gold')],
    sections: [
      {id: 'players', column: 0, row: 3, columns: 1, rows: 17, overflow: 'count', overflowFormat: '&8and {count} more', sort: [{by: 'subject.name'}]},
      {id: 'guards', column: 1, row: 1, columns: 2, rows: 19, filter: 'subject.op'},
    ],
    skins: {gold: {value: 'ewogICJ0ZXh0dXJlcyIgOiB7fQp9'}},
    variants: [],
  },
};

const surface = {
  schemaVersion: 1, revision: 1, surface: 'bossbar', show: true, group: 'raids', select: {priority: 5, when: 'true'},
  presentation: {title: '&c&lDragon raid &7wave 3 of 5', progress: '0.6', color: 'red', style: 'segmented_10', flags: ['darken_sky'], ttlTicks: 200},
  variants: [look('won', 'viewer.healthPercent > 90', {title: '&aRaid won', progress: '1', color: 'green'})],
  on: [{trigger: 'interval', everyTicks: 6000, when: 'viewer.level > 3'}, {trigger: 'world_change', worlds: ['world_nether']}],
};

const greeting = {
  schemaVersion: 1, revision: 1, surface: 'title', show: true, select: {priority: 0, when: 'true'},
  presentation: {title: '&6Welcome, {{ player.name }}', subtitle: '&7Season 4 has begun', fadeInTicks: 10, stayTicks: 60, fadeOutTicks: 20},
  variants: [], on: [{trigger: 'join'}],
};

const motd = {
  schemaVersion: 1, revision: 3, show: true,
  entries: [
    {lines: ['&6&lTwin Peaks &7survival', '&fSeason 4 has begun'], sample: ['&7Now playing', '&fMagic_Psycho', '&fPsycho_Magic'], online: '42', max: '100'},
    {lines: ['&cThe event starts at eight', '&7Bring a pickaxe'], select: {hostnames: ['event.example.net']}, weight: 3},
  ],
  links: [
    {type: 'website', url: 'https://example.net'},
    {label: '&bMap', url: 'https://map.example.net'},
    {type: 'support', url: 'https://example.net/help'},
  ],
};

const channel = {
  schemaVersion: 2, revision: 2, show: 'true',
  channel: {name: 'global', aliases: ['g', 'all'], default: true, scope: 'global', radius: 0, permission: '', priority: 0, cooldownTicks: 0},
  format: "<hover:show_text:'{{ card }}'>{{ sender.groupName != '' ? '&7[' + sender.groupName + ']' : '' }}</hover> &f{{ sender.name }}&8: &f{{ message }}",
  card: ['&6{{ sender.name }}', '&7World &f{{ sender.worldName }}'],
  mentions: {
    enabled: true, pattern: '@{name}', render: '<gold><bold>@{{ mention.name }}</bold></gold>',
    messageFormat: '<yellow>{{ sender.name }}: {{ message }}</yellow>', sound: 'minecraft:block.note_block.bell', permission: 'gloss.chat.mention',
  },
  items: {enabled: true, token: '[item]', permission: 'gloss.chat.item'},
  links: {enabled: true, render: '&9&n{{ link.host }}'},
  filters: [{match: 'badword', replace: '***'}, {match: '(?i)new build', replace: 'old build'}],
  filtering: {syntax: 're2'},
  throttle: {repeatWindowTicks: 100, maxRepeats: 1, minIntervalTicks: 10},
  variants: [{id: 'staff', priority: 10, when: "sender.groupName == 'admin'", format: '&c{{ sender.name }}&8: &f{{ message }}'}],
};

const connections = {
  schemaVersion: 1, revision: 1, show: true,
  join: {
    enabled: true, show: true, audience: 'network', presentation: {text: '&a+ &f{{ subject.name }} &7joined'},
    variants: [look('operator', 'subject.op', {text: '&6{{ subject.name }} &7is here'})],
  },
  leave: {enabled: true, show: true, audience: 'network', presentation: {text: '&c- &f{{ subject.name }} &7left'}, variants: []},
};

const bubbleStyle = {
  schemaVersion: 5, revision: 1, show: true, prefix: '&7', offset: [0, 0.3, 0], wordWrapChars: 32, maxAliveMs: 5000,
  followPlayer: true, hideOwn: true, stackDistance: 0.26, maxPerSender: 4, overflow: 'replace-oldest', format: '{message}',
  motion: {
    translation: {x: '0', y: '10 * pow(clamp((ageMs - lifetimeMs + 2000) / 2000, 0, 1), 16)', z: '0'},
    scale: {x: '1', y: '1', z: '1'}, rotation: {x: '0', y: '0', z: '0'}, opacity: '1',
  },
  shimmer: {spawn: true, flyAway: true, color: '#ffffff', width: 3, durationMs: 700, spawnDelayMs: 400, flyAwayLeadMs: 700},
  box: {enabled: true, padding: 4, borderWidth: 1, backgroundArgb: '#B31B1B22', borderArgb: '#FFAAAAAA'},
};

const emoji = {schemaVersion: 1, revision: 1, trigger: '<3', emoji: 'U+2764;', enabled: true};

const leaderboard = {
  schemaVersion: 1, revision: 1, source: {type: 'statistic', statistic: 'MINE_BLOCK', material: 'DIAMOND_ORE'},
  size: 10, order: 'desc', reset: 'monthly', includeOffline: true, format: {value: '&b{{ value }}', name: '{{ name }}'},
};

const documents = {
  scoreboard: ['scoreboard', scoreboard], tablist: ['tablist', tablist], surface: ['surface', surface], greeting: ['surface', greeting],
  motd: ['motd', motd], channel: ['channel', channel], connections: ['connections', connections],
  bubbleStyle: ['bubbleStyle', bubbleStyle], emoji: ['emoji', emoji], leaderboard: ['leaderboard', leaderboard],
};

module.exports = documents;

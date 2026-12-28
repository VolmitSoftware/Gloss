import 'package:gloss_editor/state/workspace.dart' show WorkspaceDocKind;

const String _ofFile = 'What every file has, no value of the display.';
const String _names = 'Only names it for the other parts and for messages.';
const String _pack = 'The network keeps the skins; the stage says so.';
const String _world = 'Compares it with other documents, as World does.';
const String _engine = 'A limit of the RE2 engine in web/channel-filters.js.';
const String _begins = 'The player begins with what the file asks him for.';
const String _flat = 'Only what is no text throws a shadow or glows here.';
const String _command = 'Decides on the server who writes and who hears.';

/// The fields that no stage shows, each with the reason. A path stands for
/// everything that begins with it.
const Map<String, String> everywhere = <String, String>{
  '.schemaVersion': _ofFile,
  '.revision': _ofFile,
  '.preset': 'presets_test.dart draws every kind with a preset.',
};

final Map<WorkspaceDocKind, Map<String, String>>
notShown = <WorkspaceDocKind, Map<String, String>>{
  WorkspaceDocKind.menu: <String, String>{
    for (final String kind in const <String>[
      'item',
      'block',
      'customItem',
      'playerHead',
    ])
      for (final String words in const <String>['name', 'lore'])
        '.components[].data<button>.icon<$kind>.$words':
            'Says it in a window. In the world an item has no words.',
    '.components[].data<button>.icon<playerHead>.player': _pack,
    '.components[].data<button>.icon<playerHead>.refreshTicks': _pack,
    for (final String style in const <String>['icon', 'tooltip'])
      '.components[].data<button>.$style.style.culling':
          'Lets the client leave it out; the stage never does.',
    '.components[].data<button>.tooltip.style.shadowR': _flat,
    '.components[].data<button>.tooltip.style.shadowS': _flat,
    '.components[].data<button>.tooltip.style.glow': _flat,
    '.actions{}[]': 'actions_test.dart calls them.',
    '.components[].data<button>.actions[]': 'actions_test.dart runs them.',
    for (final String field in const <String>[
      'data<button>.hoverDurationTicks',
      'data<toggle>.hoverDurationTicks',
      'data<button>.hoverEasing',
      'data<toggle>.hoverEasing',
      'data<button>.tooltip.delayTicks',
      'motion.ticks',
    ])
      '.components[].$field':
          'The time stands here; menus/menu_run_test.dart lets it pass.',
    '.components[].data<button>.icon<item>.customModelValue':
        'Asks a resource pack; the editor has the pictures of the game.',
  },
  WorkspaceDocKind.hologram: <String, String>{
    '.anchor.world': _world,
    '.actions[].type': 'actions_test.dart plays every type.',
    '.refreshTicks':
        'What moves in a text is read with every tick, and the rest stands.',
  },
  WorkspaceDocKind.bubbleStyle: <String, String>{
    '.blacklistWorlds': _world,
    '.select.': _world,
    '.refresh.visibilityTicks': 'The stage asks the condition with every tick.',
    '.particleLayers[].target.component': 'Only a menu has components.',
  },
  WorkspaceDocKind.entityOverlays: <String, String>{
    for (final String limit in const <String>[
      'maxEntitiesPerViewer',
      'maxActiveOverlays',
      'snapshotReadLimit',
    ])
      '.$limit': 'Counts entities; the stage has one.',
    '.lines[].id': _names,
    '.hitHighlightMs':
        'The time stands here; world/entity_overlays_test.dart lets it pass.',
  },
  WorkspaceDocKind.nameplate: <String, String>{
    '.select.priority': _world,
    '.select.permission': _begins,
  },
  WorkspaceDocKind.nametag: <String, String>{
    '.select.priority': _world,
    '.select.permission': _begins,
    '.presentation.collision': 'Nobody is there to push the player.',
  },
  WorkspaceDocKind.damageIndicators: <String, String>{
    '.limits.maxPendingSamples': 'Counts entities; the stage has one.',
  },
  WorkspaceDocKind.behavior: <String, String>{
    '.': 'triggers_test.dart and actions_test.dart play them.',
  },
  WorkspaceDocKind.channel: <String, String>{
    '.channel.aliases': _command,
    '.channel.default': _command,
    '.channel.scope': _command,
    '.channel.radius': _command,
    '.channel.permission': _command,
    '.channel.priority': _command,
    '.channel.cooldownTicks': _command,
    '.mentions.permission': 'The sample says whether the sender has it.',
    '.items.permission': 'The sender of the sample has it.',
    '.throttle.': 'Holds for the next message, see hud/channel_test.dart.',
    '.filtering.': _engine,
    '.variants[].mentions.permission':
        'The sample says whether the sender has it.',
    '.variants[].items.permission': 'The sender of the sample has it.',
    '.variants[].throttle.':
        'Holds for the next message, see hud/channel_test.dart.',
    '.variants[].filtering': _engine,
  },
  WorkspaceDocKind.connections: <String, String>{
    '.join.audience': 'Only Velocity tells more than one server.',
    '.switch': 'Only Velocity tells of a change of the server.',
  },
  WorkspaceDocKind.containerPreview: <String, String>{
    '.match.entities[]': _world,
    '.match.priority': _world,
    '.variants[].entities[]': _world,
    '.contentRefreshTicks': 'The stage reads everything again with every tick.',
    '.accessCheckTicks': 'Nobody locks the block while the card is open.',
    '.elements[].repeat.var':
        'No file is valid without the name that its expressions have.',
  },
  WorkspaceDocKind.glyph: <String, String>{
    '.namespace': 'Names the files of the resource pack.',
    '.font': 'Names the files of the resource pack.',
    '.overlays[].anchor': 'The server reads it and uses it nowhere.',
    '.waypointStyles[].id': _names,
    '.waypointStyles[].nearDistance':
        'The stage shows every picture of the style beside the others.',
    '.waypointStyles[].farDistance':
        'The stage shows every picture of the style beside the others.',
    '.waypointStyles[].sprites[].id': _names,
  },
  WorkspaceDocKind.inventory: <String, String>{
    '.refresh.': 'The stage reads everything again with every tick.',
    '.list.refreshTicks': 'The stage reads everything again with every tick.',
    '.closeOnTeleport': 'Nobody goes elsewhere while the window is open.',
    '.select.': _world,
    '.actions{}[]': 'actions_test.dart calls them.',
  },
  WorkspaceDocKind.leaderboard: <String, String>{
    '.source.': 'The numbers of the server; the stage has its own.',
    '.includeOffline': 'The numbers of the server; the stage has its own.',
    '.sample.playersPerTick': 'How fast the server counts.',
  },
  WorkspaceDocKind.marker: <String, String>{
    for (final String each in const <String>['world', 'x', 'y', 'z'])
      '.anchor.$each':
          'The sample says how far away it is; World has the place.',
    '.anchor.entity': 'Only the server knows the entity of this id.',
    '.anchor.player': 'Only the server knows the player of this id.',
  },
  WorkspaceDocKind.motd: <String, String>{
    '.links[].url': 'Behind a button of the client, which only has the label.',
  },
  WorkspaceDocKind.panel: <String, String>{
    '.id': _names,
    '.uuid': _names,
    '.transform.world': _world,
    for (final String each in const <String>['.', '<player>.'])
      '.follow${each}targetPlayerUuid':
          'Only the server knows the player of this id.',
    for (final String each in const <String>[
      '.mode=permission',
      '.viewPermission',
      '.interactPermission',
      '<permission>.',
    ])
      '.visibility$each': 'The sample says what he may do.',
  },
  WorkspaceDocKind.realDrops: <String, String>{
    '.presentation.limits.maxVisualsPerChunk':
        'Counts all stacks of a chunk; the stage has one.',
    '.presentation.limits.viewRange': 'The stage stands nearer than any range.',
    '.presentation.landing.tiltDegrees':
        'Only for a stack that lay there before the server knew of it.',
    '.presentation.labels.preserveCustomNames':
        'For a name of the entity; the stage names the item.',
    '.presentation.filters.onlyPlayerDrops': 'Somebody threw the stack.',
  },
  WorkspaceDocKind.scoreboard: <String, String>{
    '.select.': _world,
    '.presentation.lines[].id': _names,
    '.presentation.layout.overflow=':
        'Too many rows are a fault then, which Checks names.',
    '.presentation.layout.sections{}[].id': _names,
    '.presentation.layout.pages[].lines[].id': _names,
  },
  WorkspaceDocKind.strings: <String, String>{
    '.locale': 'Says who gets the file; the stage shows this one.',
    '.fallback': 'Says who gets the file; the stage shows this one.',
  },
  WorkspaceDocKind.surface: <String, String>{
    '.group': _world,
    '.select.priority': _world,
    '.presentation.priority': _world,
    '.on[].when': 'The stage sends whatever it says; World goes by it.',
    '.on[].everyTicks': 'The time line has one sending.',
    '.on[].trigger=interval': 'The time line has one sending.',
  },
  WorkspaceDocKind.tablist: <String, String>{
    '.layout.slots[].skin': _pack,
    '.layout.skins{}': _pack,
  },
  WorkspaceDocKind.waypoint: <String, String>{
    '.anchor': 'The sample says how far away it is; World has the place.',
  },
};

/// The fields of particle layers, which many kinds have.
final Map<String, String> _ofLayers = <String, String>{
  '.id': _names,
  '.emission.pattern=scan': 'The server plays it as chase.',
  for (final String point in <String>[
    'from',
    'to',
    'points[]',
  ]) ...<String, String>{
    '.geometry.$point=': 'Only for the scope world, which no stage draws.',
    '.geometry.$point.entity': 'Only the server knows the entity of this id.',
  },
};

/// The reason why [field] of [kind] shows nowhere, or null when it has to.
String? whyNotShown(WorkspaceDocKind kind, String field) {
  if (field.endsWith('particleLayers[].target.scope=component') &&
      kind != WorkspaceDocKind.menu) {
    return 'Only a menu has components.';
  }
  for (final MapEntry<String, String> each in _ofLayers.entries) {
    if (field.contains('particleLayers[]${each.key}')) return each.value;
  }
  for (final Map<String, String> reasons in <Map<String, String>>[
    everywhere,
    ?notShown[kind],
  ]) {
    for (final MapEntry<String, String> each in reasons.entries) {
      if (field.startsWith(each.key)) return each.value;
    }
  }
  return null;
}

/// The fields of actions that neither the World nor Play shows.
const Map<String, String> _noAction = <String, String>{
  '<navigate>.list': 'The server reads it and uses it nowhere.',
  '<book>.author': 'The client never shows it in an open book.',
  '<give>.dropIfFull': 'The player of the World has room for it.',
  '<economy>.': 'The editor has no bank, so Play names the action.',
  '<broadcast>.scope': _alone,
  '<broadcast>.radius': _alone,
  '<broadcast>.permission': _alone,
  '<effect>.ticks': 'The World only names an effect.',
  '<effect>.target': _alone,
  '<particle>.at': _alone,
  '<setState>.target': _alone,
  '<addState>.target': _alone,
  '<clearState>.target': _alone,
  '<sky>.border.': 'No stage draws the border of a world.',
  '<camera>.': 'The World only names a ride.',
  '<glow>.target': _alone,
  '<dialog>.inputs[].maxLength': 'Holds back a letter that somebody types.',
  '<dialog>.inputs[].step': 'Rounds what somebody drags.',
  '<dialog>.inputs[].maxLines': 'Holds back a line that somebody types.',
  '<dialog>.unsupported[]': 'Only for a client that has no dialogs.',
  '<surface>.audience.scope': _alone,
  '<surface>.audience.radius': _alone,
};
const String _alone = 'He who presses is the only one there.';

String? whyNoAction(String field) => <String>[
  for (final MapEntry<String, String> each in _noAction.entries)
    if (field.startsWith(each.key)) each.value,
].firstOrNull;

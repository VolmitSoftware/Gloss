import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';
import 'package:block_stage/block_stage.dart' show ScreenPoint, Vector3;
import 'package:gloss_editor/kinds/kinds.dart';
import 'package:gloss_editor/kinds/menu/menu_play.dart' show MenuPlay;
import 'package:gloss_editor/kinds/menu/menu_player.dart' show MenuPlayer;
import 'package:gloss_editor/mcp/stage_copy.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/stage/hud/hud_mark.dart' show HudSheet, HudSpot;
import 'package:gloss_editor/stage/hud/hud_pack.dart';
import 'package:gloss_editor/stage/hud/hud_stage.dart';
import 'package:gloss_editor/stage/hud/hud_view.dart' show HudPress;
import 'package:gloss_editor/stage/hud/parts/server_list.dart';
import 'package:gloss_editor/stage/sample.dart' show Sample, SampleGameMode;
import 'package:gloss_editor/stage/slots.dart'
    show StageInput, StagePoint, WorldMark, WorldPicture;
import 'package:gloss_editor/stage/world_corners.dart';
import 'package:gloss_editor/stage/stage_frame.dart' show StageFrame;
import 'package:gloss_editor/stage/stage_state.dart' show ViewSwitch;
import 'package:gloss_editor/stage/world_controller.dart';
import 'package:gloss_editor/state/workspace.dart' show WorkspaceDocKind;

/// What a person does with a stage before looking at it.
final class Situation {
  const Situation({this.first, this.each, this.inPlay = false});

  /// Done once. False when this stage has nothing to do it with.
  final bool Function(StageCopy copy)? first;

  /// Done anew after every change.
  final void Function(StageCopy copy)? each;
  final bool inPlay;
}

/// Everything the bar of a stage and its sample offer, one after the other.
List<Situation> situationsOf(KindSpec spec) => <Situation>[
  ...?_ofKind[spec.kind],
  const Situation(),
  for (final bool asPlayer in const <bool>[true, false])
    Situation(first: (StageCopy copy) => copy.lookAsPlayer(on: asPlayer)),
  for (final SampleRow row in spec.sampleRows)
    if (_other(row) case final Object value)
      _sample(spec, <String, Object>{row.id: value}),
  Situation(
    first: (StageCopy copy) {
      final WorkChoice<String>? choice = copy.page
          .widgets<WorkChoice<String>>()
          .firstOrNull;
      copy.page.run(() => choice?.onChanged(choice.options.last.value));
      return choice != null;
    },
  ),
];

Object? _other(SampleRow row) => switch (row) {
  SampleSwitch(:final bool fallback) => !fallback,
  SampleChoice(:final String fallback, :final List<(String, Words)> options) =>
    options.firstWhere(((String, Words) it) => it.$1 != fallback).$1,
  _ => null,
};

Situation _sample(KindSpec spec, Map<String, Object> values) => Situation(
  first: (StageCopy copy) {
    for (final SampleRow row in spec.sampleRows) {
      if (values[row.id] case final Object value) {
        copy.page.run(
          () => copy.session.sample.setExtra(spec.kind, row, value),
        );
      }
    }
    return true;
  },
);

const Situation _played = Situation(inPlay: true);

/// What shows on the canvas needs no try in the world, where each one is slow.
const List<Situation> _drawnThenPlayed = <Situation>[Situation(), _played];

final Map<WorkspaceDocKind, List<Situation>>
_ofKind = <WorkspaceDocKind, List<Situation>>{
  WorkspaceDocKind.menu: const <Situation>[
    Situation(),
    Situation(each: _pointsAtPart, inPlay: true),
    Situation(first: _asPlayer, each: _pressesPart, inPlay: true),
    Situation(first: _asPlayer, each: _walksAway, inPlay: true),
    Situation(each: _dies, inPlay: true),
    Situation(each: _teleports, inPlay: true),
  ],
  WorkspaceDocKind.inventory: _drawnThenPlayed,
  WorkspaceDocKind.containerPreview: _drawnThenPlayed,
  WorkspaceDocKind.panel: const <Situation>[
    Situation(),
    _played,
    Situation(first: _looksAside, inPlay: true),
  ],
  WorkspaceDocKind.motd: <Situation>[
    for (final (String instant, String protocol) in const <(String, String)>[
      ('2026-01-05T12:00:00Z', '779'),
      ('2026-01-05T12:00:01Z', '700'),
    ])
      _sample(specOf(WorkspaceDocKind.motd), <String, Object>{
        'simulate': true,
        'time': instant,
        'protocol': protocol,
      }),
    Situation(each: (StageCopy copy) => _press(copy, HudServerList.join)),
  ],
  WorkspaceDocKind.hologram: const <Situation>[
    Situation(),
    Situation(first: _asPlayer, each: _turnsPages),
    Situation(first: _showsBoxes),
  ],
  WorkspaceDocKind.bubbleStyle: const <Situation>[
    Situation(first: _fromBehind),
    Situation(first: _sendsAside),
  ],
  WorkspaceDocKind.nameplate: <Situation>[
    const Situation(first: _fromBehind),
    _as((Sample person) => person.sneaks = true),
    _as((Sample person) => person.gameMode = SampleGameMode.spectator),
  ],
  // Its bar has three colours.
  WorkspaceDocKind.entityOverlays: <Situation>[
    for (final double health in const <double>[9.5, 2.5])
      _sample(specOf(WorkspaceDocKind.entityOverlays), <String, Object>{
        'target-health': health,
      }),
  ],
  // He looks up, so that the arrow leads back.
  WorkspaceDocKind.marker: const <Situation>[Situation(first: _turnsAway)],
  WorkspaceDocKind.realDrops: <Situation>[
    for (final Map<String, Object> drop in const <Map<String, Object>>[
      <String, Object>{'item': 'oak_planks'},
      <String, Object>{'item': 'diamond', 'custom-name': 'Star'},
      <String, Object>{'item': 'white_carpet', 'water': true},
      <String, Object>{'item': 'bundle'},
    ])
      _sample(specOf(WorkspaceDocKind.realDrops), drop),
  ],
  WorkspaceDocKind.waypoint: <Situation>[
    _sample(specOf(WorkspaceDocKind.waypoint), <String, Object>{
      'distance': 20.0,
    }),
  ],
  // Hit again and again, for the limits.
  WorkspaceDocKind.damageIndicators: <Situation>[const Situation(first: _hits)],
  WorkspaceDocKind.channel: <Situation>[
    Situation(
      first: (StageCopy copy) => _say(copy, 'Is the garden open, @Steve?'),
    ),
  ],
  WorkspaceDocKind.glyph: <Situation>[
    const Situation(first: _saysGlyphs),
    Situation(
      first: (StageCopy copy) {
        final HudStage stage = copy.page.widgets<HudStage>().single;
        copy.page.run(stage.tools.single.onPressed!);
        return _saysGlyphs(copy);
      },
    ),
  ],
  // Sent again while it still shows, so that the queue has something.
  WorkspaceDocKind.surface: <Situation>[
    Situation(
      first: (StageCopy copy) {
        copy.page.run(
          () => copy.session.ui.setGroup('surface/looks/placement', true),
        );
        return true;
      },
    ),
    const Situation(each: _sendAgain),
  ],
};

void _sendAgain(StageCopy copy) {
  copy.session.playback
    ..play()
    ..seek(1);
  for (int at = 0; at < 6; at++) {
    _press(copy);
  }
}

/// Presses what answers to [id], or beside everything.
void _press(StageCopy copy, [Object? id]) {
  final HudSheet sheet = HudSheet(
    HudPack.of(copy.session.host).font!,
    320,
    240,
  );
  copy.page.widgets<HudStage>().single.onPress?.call(
    HudPress(0, 0, sheet, spot: id == null ? null : HudSpot(id, 0, 0, 1, 1)),
  );
}

bool _fromBehind(StageCopy copy) => _switches(copy, 'From behind');
bool _showsBoxes(StageCopy copy) => _switches(copy, 'Press boxes');

/// False when the View of this stage has no [label].
bool _switches(StageCopy copy, String label) {
  final ViewSwitch? view = copy.page
      .widgets<StageFrame>()
      .single
      .view
      .where((ViewSwitch it) => it.label == label)
      .firstOrNull;
  if (view == null) return false;
  copy.page.run(() => view.onChanged(true));
  return true;
}

/// Goes to the first page with the shift key held, then presses twice.
void _turnsPages(StageCopy copy) {
  for (final bool sneaks in const <bool>[true, false, false]) {
    copy.page.run(() => copy.session.sample.sneaks = sneaks);
    copy.layers();
    if (_worldOf(copy).marks
            .where((WorldMark it) => it.key.startsWith('hologram/press-'))
            .firstOrNull
            ?.onPress
        case final void Function() press) {
      copy.page.run(press);
    }
  }
}

WorldController _worldOf(StageCopy copy) =>
    copy.page.widgets<PlatformSlot<WorldPicture>>().first.data.world;

/// Lets the camera arrive where the stage has sent it.
void arrive(StageCopy copy) {
  copy.layers();
  copy.page
      .widgets<PlatformSlot<WorldPicture>>()
      .firstOrNull
      ?.data
      .world
      .rig
      .advance(2);
}

/// The first part of a menu that does something.
WorldMark? _partOf(StageCopy copy) {
  copy.layers();
  return _worldOf(copy).marks
      .where((WorldMark it) => it.onPress != null)
      .firstOrNull;
}

/// Long after what the looks show, because the lines of the chat pile up.
void _pressesPart(StageCopy copy) {
  copy.session.playback.showAt(copy.session.playback.ms + 60000);
  _opensAnew(copy);
  if (_partOf(copy)?.onPress case final void Function() press) {
    copy.page.run(press);
  }
}

void _pointsAtPart(StageCopy copy) {
  final StageInput input = copy.page
      .widgets<PlatformSlot<WorldPicture>>()
      .first
      .data
      .input;
  copy.page.run(() => input.onLeave?.call());
  final WorldMark? part = _partOf(copy);
  if (part == null) return;
  final List<ScreenPoint> corners = _worldOf(copy).seen!.cornersOf(part.key)!;
  double x = 0, y = 0;
  for (final ScreenPoint corner in corners) {
    x += corner.x / corners.length;
    y += corner.y / corners.length;
  }
  copy.page.run(() => input.onHover!(StagePoint(x, y)));
}

/// A menu that has closed stays closed for whoever stands before it.
void _opensAnew(StageCopy copy) {
  copy.page.run(
    copy.page
        .widgets<StageFrame>()
        .single
        .tools
        .firstWhere((WorkTool it) => it.label == 'Reopen here')
        .onPressed!,
  );
  copy.layers();
}

/// Away from a menu that opened where he stood.
void _walksAway(StageCopy copy) {
  final WorldController world = _worldOf(copy);
  for (final double way in const <double>[0, 3, 6, 9]) {
    copy.page.run(
      () => world.walk.stand(
        MenuPlayer.start.feet + Vector3(0, 0, way),
        yaw: MenuPlayer.start.yaw,
        pitch: 0,
      ),
    );
    world.rig.advance(.05);
    copy.layers();
    if (way == 0) _opensAnew(copy);
  }
}

void _dies(StageCopy copy) => _once(copy, MenuPlay.dies);
void _teleports(StageCopy copy) => _once(copy, MenuPlay.teleports);

/// Turns [row] of the sample off and on again.
void _once(StageCopy copy, SampleSwitch row) {
  _opensAnew(copy);
  for (final bool on in const <bool>[false, true]) {
    copy.page.run(
      () => copy.session.sample.setExtra(WorkspaceDocKind.menu, row, on),
    );
    copy.layers();
  }
}

/// The person of the sample, changed.
Situation _as(void Function(Sample person) change) => Situation(
  first: (StageCopy copy) {
    copy.page.run(() => change(copy.session.sample));
    return true;
  },
);

/// The player walks over the ground while he speaks.
bool _sendsAside(StageCopy copy) {
  copy.layers();
  copy.session.playback.seek(0);
  final WorldController world = _worldOf(copy);
  final ScreenPoint to = world.seen!.locate(const Vector3(1.7, 0, .9))!;
  copy.page.run(() => world.onPick!(StagePoint(to.x, to.y)));
  return true;
}

bool _looksAside(StageCopy copy) {
  _asPlayer(copy);
  copy.layers();
  copy.page.run(() => _worldOf(copy).turnBy(25, 15));
  return true;
}

bool _asPlayer(StageCopy copy) => copy.lookAsPlayer(on: true);

bool _turnsAway(StageCopy copy) {
  copy.layers();
  final WorldController world = _worldOf(copy);
  copy.page.run(() => world.turnBy(0, -80));
  return true;
}

bool _hits(StageCopy copy) {
  final WorldController world = _worldOf(copy);
  copy.layers();
  for (final double tick in const <double>[4, 10]) {
    copy.session.playback
      ..seek(tick)
      ..play();
    copy.page.run(
      world.marks.firstWhere((WorldMark it) => it.key == 'target').onPress!,
    );
  }
  copy.session.playback.seek(0);
  return true;
}

/// Writes [text] into the chat of the stage.
bool _say(StageCopy copy, String text) {
  copy.page.role('textbox').edit(text);
  copy.page.press('Enter');
  return true;
}

bool _saysGlyphs(StageCopy copy) => _say(
  copy,
  "a:cover:b{{shift(8)}}c{{px(glyph('coin'))}}{{overlay('top')}}{{overlay('center')}}"
  "{{overlay('bottom')}}d",
);

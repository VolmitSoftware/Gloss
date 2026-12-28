import 'package:arcane_ui/arcane_ui.dart'
    show BuildContext, StatelessWidget, Widget;
import 'package:block_stage/block_stage.dart' show TextRun, Vector3;

import '../../l10n/hui_localizations.dart';
import '../../logic/gloss_text.dart';
import '../../logic/player_identity_preview.dart';
import '../../model/gloss_nameplate.dart';
import '../../model/gloss_nametag.dart';
import '../../model/json_codec.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/specs.dart';
import '../../stage/sample.dart';
import '../../stage/stage_situation.dart';
import '../../stage/world_handles.dart';
import '../../stage/world_text.dart';
import '../../state/editor_store.dart';
import '../../state/workspace.dart';
import '../scoreboard/game_text.dart';
import 'person_stage.dart';
import 'nameplate_spec.dart';
import 'shown_name.dart';

/// The plate over the head of the sample player.
class NameplateStage extends StatelessWidget {
  const NameplateStage(this.context, {super.key});

  final PropertyContext context;

  @override
  Widget build(BuildContext context) => PersonStage(
    part: this.context,
    label: huiText('Nameplate'),
    asks: this.context.workspace.store.nameplateDoc?.select.permission ?? '',
    draw: (PersonNow now) {
      final GlossNameplateDoc? doc = this.context.workspace.store.nameplateDoc;
      return doc == null ? null : nameplateOver(doc, now);
    },
  );
}

/// The plate of [doc] over the head of a player.
OverHead nameplateOver(GlossNameplateDoc doc, PersonNow now) {
  final StageSituation situation = now.situation;
  final PropertyContext context = situation.part;
  final GameText text = situation.text.every(_paceTicks);
  final Sample sample = now.person;
  final bool isSelf = situation.fromBehind && now.who == null;
  final bool isInvisible = sample.extra<bool>(
    WorkspaceDocKind.nameplate,
    NameplateSpec.invisible,
  );
  final bool isNpc = sample.extra<bool>(
    WorkspaceDocKind.nameplate,
    NameplateSpec.npc,
  );
  final NameSubject subject = NameSubject(
    context,
    who: now.who,
    isSneaking: now.sneaks,
    isInvisible: isInvisible,
    isNpc: isNpc,
    isSelf: isSelf,
    health: now.life.health,
  );
  final String? open = DrawnLook.openIn(context);
  final GlossNameplateVariant? look = open == null
      ? subject.lookOf(doc.variants, _rule)
      : _named(doc.variants, open);
  final GlossNameplatePresentation plate =
      look?.presentation ?? doc.presentation;
  final String color =
      plate.relations
          .where((GlossNameplateRelation relation) {
            return subject.matches(relation.when);
          })
          .firstOrNull
          ?.color ??
      '';
  final List<int> shown = <int>[
    for (final (int at, GlossNameplateLine line) in plate.lines.indexed)
      if (text.shows(line.show, viewer: subject.scope)) at,
  ];
  final List<String> lines = <String>[
    for (final int at in shown)
      '$color${_withHealth(plate.lines[at].text, plate, subject)}',
  ];
  final NameRefusal? refusal =
      (open == null
          ? subject.refusal(
              text,
              show: doc.extras['show'],
              permission: doc.select.permission,
              when: doc.select.when,
            )
          : null) ??
      _hidden(
        plate,
        isSneaking: now.sneaks,
        isInvisible: isInvisible,
        isSpectator: sample.gameMode == SampleGameMode.spectator,
        isNpc: isNpc,
        isSelf: isSelf,
      ) ??
      (lines.isEmpty && plate.lines.isNotEmpty
          ? NameRefusal(
              huiText('No lines are visible for this sample.'),
              isPose: true,
            )
          : null);
  final List<GlossLineRender> rows = glossDisplayLines(
    text.line(
      lines.join('\n'),
      rich: true,
      samples: subject.texts(
        text.store.workspaceNames,
        name: resolveIdentityPreviewName(
          _Tags.of(text.store),
          subject.scope,
          animations: text.store.workspaceAnimations,
          emoji: text.store.workspaceEmoji,
          nowMs: text.ms,
        ),
      ),
    ),
  );
  final List<List<TextRun>> runs = rowsOf(rows);
  final ({double width, double height}) size = sizeOfRows(
    runs,
    situation.models.font,
    plate.style,
  );
  final WorldHandles handles = WorldHandles.ofLook(
    situation,
    OverHead.text,
    look?.id,
  );
  if (now.isEdited) {
    handles.lift(
      path: const JsonPath('offset'),
      from: now.head,
      value: plate.offset,
      min: -2,
      max: 8,
      width: size.width,
    );
  }
  return OverHead(
    things: textDisplay(
      now.key ?? OverHead.text,
      place: now.head + Vector3(0, plate.offset, 0),
      rows: runs,
      style: plate.style,
      box: plate.box,
      pressable: now.isEdited,
    ),
    handles: handles,
    rowAt: (int? row) => handles.placeOf(
      row != null && rows.length == shown.length && row < shown.length
          ? JsonPath('lines[${shown[row]}].text')
          : const JsonPath('lines'),
    ),
    top: plate.offset + size.height,
    width: size.width,
    words: rows.map(plainGlossLine).join(' '),
    caption: DrawnLook(
      look?.id ?? '',
      open: open != null,
    ).caption(any: doc.variants.isNotEmpty),
    refusal: refusal,
    isInvisible: isInvisible,
    moves: text.moves,
  );
}

/// Plates are overlays of players, which the server looks at this often.
const int _paceTicks = 5;

LookRule _rule(GlossNameplateVariant look) => LookRule(
  look.id,
  priority: look.priority,
  permission: look.permission,
  condition: look.when,
);

GlossNameplateVariant? _named(List<GlossNameplateVariant> looks, String key) {
  final int at = DrawnLook.indexOf(<String>[
    for (final GlossNameplateVariant look in looks) look.id,
  ], key);
  return at < 0 ? null : looks[at];
}

/// The setting that hides the plate in the state of the player.
NameRefusal? _hidden(
  GlossNameplatePresentation plate, {
  required bool isSneaking,
  required bool isInvisible,
  required bool isSpectator,
  required bool isNpc,
  required bool isSelf,
}) {
  final Words? setting = plate.hideSneaking && isSneaking
      ? NameplateSpec.hideSneaking.label
      : plate.hideInvisible && isInvisible
      ? NameplateSpec.hideInvisible.label
      : plate.hideSpectator && isSpectator
      ? NameplateSpec.hideSpectator.label
      : !plate.includeNpcs && isNpc
      ? NameplateSpec.includeNpcs.label
      : !plate.showSelf && isSelf
      ? NameplateSpec.showSelf.label
      : null;
  return setting == null ? null : NameRefusal.by(setting);
}

String _withHealth(
  String line,
  GlossNameplatePresentation plate,
  NameSubject subject,
) => line
    .replaceAll(
      '{bar}',
      plate.healthBar.render(
        plate.healthSegments.clamp(1, 40),
        subject.health,
        subject.maxHealth,
        subject.health,
      ),
    )
    .replaceAll('{health}', plate.healthBar.number(subject.health))
    .replaceAll('{max_health}', plate.healthBar.number(subject.maxHealth));

/// The nametags of the workspace, which decide how the name in a plate reads.
/// They are read again only after one of them changed.
final class _Tags {
  _Tags(this._sources, this.docs);

  final List<String> _sources;
  final List<({String id, GlossNametagDoc doc})> docs;

  static final Expando<_Tags> _last = Expando<_Tags>();

  static List<({String id, GlossNametagDoc doc})> of(EditorStore store) {
    final List<WorkspaceDoc> tags = <WorkspaceDoc>[
      for (final WorkspaceDoc doc in store.workspace.docs)
        if (doc.kind == WorkspaceDocKind.nametag) doc,
    ];
    final _Tags? last = _last[store];
    if (last != null && last._isOf(tags)) return last.docs;
    final _Tags read = _Tags(
      <String>[
        for (final WorkspaceDoc tag in tags) ...<String>[_id(tag), tag.json],
      ],
      <({String id, GlossNametagDoc doc})>[
        for (final WorkspaceDoc tag in tags)
          if (_read(tag.json) case final GlossNametagDoc doc)
            (id: _id(tag), doc: doc),
      ],
    );
    _last[store] = read;
    return read.docs;
  }

  static String _id(WorkspaceDoc tag) => tag.runtimeId ?? tag.id;

  bool _isOf(List<WorkspaceDoc> tags) {
    if (_sources.length != tags.length * 2) return false;
    for (final (int index, WorkspaceDoc tag) in tags.indexed) {
      if (_sources[index * 2] != _id(tag) ||
          !identical(_sources[index * 2 + 1], tag.json)) {
        return false;
      }
    }
    return true;
  }

  static GlossNametagDoc? _read(String json) {
    try {
      return decodeGlossNametagDoc(json);
    } on HuiFormatException {
      return null;
    }
  }
}

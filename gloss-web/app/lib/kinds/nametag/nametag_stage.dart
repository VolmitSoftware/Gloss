import 'package:arcane_ui/arcane_ui.dart'
    show BuildContext, StatelessWidget, Widget;
import 'package:block_stage/block_stage.dart';

import '../../l10n/hui_localizations.dart';
import '../../logic/gloss_text.dart';
import '../../logic/player_identity_preview.dart';
import '../../model/gloss_nametag.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../stage/stage_situation.dart';
import '../../stage/world_handles.dart';
import '../../stage/world_text.dart';
import '../../state/editor_store.dart' show StoreOpenDocument;
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../nameplate/person_stage.dart';
import '../nameplate/shown_name.dart';
import '../scoreboard/game_text.dart';
import 'nametag_spec.dart';

/// The name over the head of the sample player.
class NametagStage extends StatelessWidget {
  const NametagStage(this.context, {super.key});

  final PropertyContext context;

  @override
  Widget build(BuildContext context) => PersonStage(
    part: this.context,
    label: huiText('Nametag'),
    asks: this.context.workspace.store.nametagDoc?.select.permission ?? '',
    draw: (PersonNow now) {
      final GlossNametagDoc? doc = this.context.workspace.store.nametagDoc;
      return doc == null ? null : nametagOver(doc, now);
    },
  );
}

/// The name of a player as the team of [doc] writes it.
OverHead nametagOver(GlossNametagDoc doc, PersonNow now) {
  final StageSituation situation = now.situation;
  final PropertyContext context = situation.part;
  final GameText text = situation.text;
  final bool isInTeam = situation.viewer.extra<bool>(
    WorkspaceDocKind.nametag,
    NametagSpec.sameTeam,
  );
  final NameSubject subject = NameSubject(
    context,
    who: now.who,
    isSneaking: now.sneaks,
    health: now.life.health,
  );
  final String? open = DrawnLook.openIn(context);
  final GlossNametagVariant? look = open == null
      ? subject.lookOf(doc.variants, _rule)
      : _named(doc.variants, open);
  final GlossNametagPresentation tag = look?.presentation ?? doc.presentation;
  final bool isSeen = switch (tag.nameTagVisibility) {
    'never' => false,
    'hide_for_other_teams' => isInTeam,
    'hide_for_own_team' => !isInTeam,
    _ => true,
  };
  final GlossLineRender line = text.line(
    nametagPreviewText(tag),
    rich: true,
    samples: subject.texts(text.store.workspaceNames),
  );
  final List<List<TextRun>> runs = <List<TextRun>>[runsOf(line)];
  return OverHead(
    things: <StageThing>[
      WorldText.nameTag(
        now.key ?? OverHead.text,
        place: now.head + const Vector3(0, _over, 0),
        rows: runs,
        sneaks: now.sneaks,
        pressable: now.isEdited,
      ),
    ],
    rowAt: (int? _) => WorldHandles.ofLook(
      situation,
      OverHead.text,
      look?.id,
    ).placeOf(const JsonPath('prefix')),
    top: _over,
    width: TextLayout.of(runs, situation.models.font).width * fontPixel,
    words: plainGlossLine(line),
    caption: DrawnLook(
      look?.id ?? '',
      open: open != null,
    ).caption(any: doc.variants.isNotEmpty),
    refusal:
        (open == null
            ? subject.refusal(
                text,
                show: doc.extras['show'],
                permission: doc.select.permission,
                when: doc.select.when,
              )
            : null) ??
        (!isSeen
            ? NameRefusal.by(NametagSpec.visibility.label!)
            : situation.fromBehind && now.who == null
            ? NameRefusal(huiText('Nobody sees his own name.'), isPose: true)
            : null),
    moves: text.moves,
  );
}

/// Blocks from the top of a creature to the upper edge of its name.
const double _over = .5;

LookRule _rule(GlossNametagVariant look) => LookRule(
  look.id,
  priority: look.priority,
  permission: look.permission,
  condition: look.when,
);

GlossNametagVariant? _named(List<GlossNametagVariant> looks, String key) {
  final int at = DrawnLook.indexOf(<String>[
    for (final GlossNametagVariant look in looks) look.id,
  ], key);
  return at < 0 ? null : looks[at];
}

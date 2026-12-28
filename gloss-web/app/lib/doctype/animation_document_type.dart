library;

import 'package:arcane_ui/arcane_ui.dart'
    show ArcaneGlyph, ArcaneIcon, IconSize;
import 'package:gloss_editor/l10n/hui_localizations.dart';

import '../config/gloss_templates.dart';
import '../logic/animation_validation.dart';
import '../logic/validation.dart' show HuiIssue;
import '../model/model.dart';
import '../state/editor_store.dart';
import '../state/workspace.dart';
import 'document_type.dart';
import 'gloss_document_type.dart';

/// The Gloss text-animation document (`AnimationDoc.java`): frames on an
/// interval, referenced from other documents as `|animation.<id>|`.
final class AnimationDocumentType extends GlossDocumentTypeAdapter {
  const AnimationDocumentType();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.animation;

  @override
  String get noun => huiText('animation');

  @override
  String get pluralLabel => huiText('Animations');

  @override
  int get tabOrder => 50;

  @override
  String? get syncWireKind => 'animation';

  @override
  ArcaneGlyph railIcon() => ArcaneIcon.film(size: IconSize.sm);

  @override
  GlossDoc decodeDoc(String json) => decodeGlossAnimationDoc(json);

  @override
  String encodeDoc(GlossDoc doc) =>
      encodeGlossAnimationDoc(doc as GlossAnimationDoc);

  @override
  GlossDoc newBlank() => buildBlankGlossAnimation();

  @override
  bool looksLike(Object? decoded) => looksLikeAnimationDoc(decoded);

  @override
  String get codeShapeError =>
      'That is not an animation document: it needs "schemaVersion" and a '
      '"frames" list.';

  @override
  String get defaultDocumentName => 'new-animation';

  @override
  List<HuiIssue> validate(DocumentStateView state) {
    final GlossDoc? doc = state.glossDoc;
    if (doc is! GlossAnimationDoc) return const <HuiIssue>[];
    return validateAnimationDoc(doc);
  }

  @override
  List<DocumentTemplateSection> get templateSections =>
      <DocumentTemplateSection>[
        DocumentTemplateSection(
          templates: <DocumentTemplate>[
            DocumentTemplate(
              id: 'animation-rainbow',
              name: 'Rainbow',
              description:
                  'The shipped default: a 60-step RGB hue gradient advancing '
                  'every 53 ms. Prefix text with |animation.rainbow| to '
                  'color it without inserting another word.',
              create: (EditorStore store) => store.newGlossDocument(
                this,
                name: 'rainbow',
                from: buildRainbowGlossAnimation(),
              ),
            ),
            for (final ({
                  String id,
                  String name,
                  String description,
                  GlossAnimationDoc Function() build,
                })
                preset
                in _effectTemplates)
              DocumentTemplate(
                id: 'animation-${preset.id}',
                name: preset.name,
                description: preset.description,
                create: (EditorStore store) => store.newGlossDocument(
                  this,
                  name: preset.id,
                  from: preset.build(),
                ),
              ),
            for (final String mode in <String>[
              'descend',
              'ascend_descend',
              'random',
            ])
              DocumentTemplate(
                id: 'animation-${mode.replaceAll('_', '-')}',
                name: switch (mode) {
                  'descend' => 'Descending frames',
                  'ascend_descend' => 'Ping-pong frames',
                  _ => 'Random frames',
                },
                description:
                    'A working multi-frame example of Gloss animation mode '
                    '$mode.',
                detail: '4 frames',
                create: (EditorStore store) => store.newGlossDocument(
                  this,
                  name: 'example-${mode.replaceAll('_', '-')}',
                  from: GlossAnimationDoc(
                    mode: mode,
                    frameIntervalMs: 250,
                    frames: <String>[
                      "{{ hex(mix(#FF55FF, #55FFFF, (sin(time.seconds * 3) + 1) / 2)) }}Frame one",
                      '&6&lFrame two',
                      '&a&oFrame three',
                      '&b&nFrame four',
                    ],
                  ),
                ),
              ),
          ],
        ),
      ];
}

final List<
  ({
    String id,
    String name,
    String description,
    GlossAnimationDoc Function() build,
  })
>
_effectTemplates =
    <
      ({
        String id,
        String name,
        String description,
        GlossAnimationDoc Function() build,
      })
    >[
      (
        id: 'marquee',
        name: 'Marquee',
        description: 'Scrolls editable text left through a fixed-width window.',
        build: buildMarqueeGlossAnimation,
      ),
      (
        id: 'timeline',
        name: 'Timeline',
        description: 'Composes timed scrolling, flashing, and replacement scenes in one loop.',
        build: buildTimelineGlossAnimation,
      ),
      (
        id: 'typewriter',
        name: 'Typewriter',
        description: 'Types, holds, and erases editable text.',
        build: buildTypewriterGlossAnimation,
      ),
      (
        id: 'flash',
        name: 'Flash / pulse',
        description: 'Alternates between two complete text snippets.',
        build: buildFlashGlossAnimation,
      ),
      (
        id: 'wipe',
        name: 'Wipe',
        description: 'Reveals and hides text while preserving its width.',
        build: buildWipeGlossAnimation,
      ),
      (
        id: 'scanner',
        name: 'Scanner',
        description: 'Moves a bright formatting band across text.',
        build: buildScannerGlossAnimation,
      ),
      (
        id: 'decode',
        name: 'Scramble / decode',
        description: 'Resolves deterministic randomized glyphs into text.',
        build: buildDecodeGlossAnimation,
      ),
      (
        id: 'odometer',
        name: 'Odometer',
        description: 'Rolls between numeric endpoints with zero padding.',
        build: buildOdometerGlossAnimation,
      ),
      (
        id: 'wave',
        name: 'Wave / chase',
        description: 'Chases formatting styles across each character.',
        build: buildWaveGlossAnimation,
      ),
    ];

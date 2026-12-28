import 'package:gloss_editor/logic/scoreboard_selection.dart';
import 'package:gloss_editor/config/gloss_templates.dart';
import 'package:gloss_editor/logic/player_identity_preview.dart';
import 'package:gloss_editor/logic/gloss_text.dart';
import 'package:gloss_editor/model/model.dart';
import 'package:test/test.dart';

import 'support/identity_context.dart';

void main() {
  test('nameplate visibility and health controls survive export', () {
    final GlossNameplateDoc doc = GlossNameplateDoc(
      presentation: GlossNameplatePresentation(
        lines: <GlossNameplateLine>[GlossNameplateLine(text: '{bar}')],
        healthSegments: 23,
        hideInvisible: false,
        hideSpectator: false,
        includeNpcs: false,
        showSelf: true,
      ),
      variants: <GlossNameplateVariant>[
        GlossNameplateVariant(
          id: 'other',
          when: 'false',
          presentation: GlossNameplatePresentation(
            healthSegments: 7,
            includeNpcs: false,
          ),
        ),
      ],
    );
    final GlossNameplateDoc decoded = decodeGlossNameplateDoc(
      encodeGlossNameplateDoc(doc),
    );
    expect(decoded.presentation.healthSegments, 23);
    expect(decoded.presentation.hideInvisible, false);
    expect(decoded.presentation.hideSpectator, false);
    expect(decoded.presentation.includeNpcs, false);
    expect(decoded.presentation.showSelf, true);
    expect(decoded.variants.single.presentation.healthSegments, 7);
    expect(decoded.variants.single.presentation.includeNpcs, false);
    expect(cloneGlossNameplateDoc(doc).toJson(), doc.toJson());
  });

  test(
    'nameplate names inherit workspace nametags with stable priority ties',
    () {
      final GlossNametagDoc first = GlossNametagDoc(
        presentation: GlossNametagPresentation(
          prefix: '&b[Member] ',
          color: 'aqua',
        ),
      );
      final GlossNametagDoc second = GlossNametagDoc(
        presentation: GlossNametagPresentation(
          prefix: '&c[Staff] ',
          color: 'red',
        ),
      );
      final GlossConditionContext scope = identityContext(
        'Builder',
        <String>{},
      );
      final String identity = resolveIdentityPreviewName(
        <({String id, GlossNametagDoc doc})>[
          (id: 'z-staff', doc: second),
          (id: 'a-member', doc: first),
        ],
        scope,
      );
      expect(renderGlossLine(identity).plainText, '[Member] Builder');
      second.select.priority = 10;
      expect(
        renderGlossLine(
          resolveIdentityPreviewName(<({String id, GlossNametagDoc doc})>[
            (id: 'z-staff', doc: second),
            (id: 'a-member', doc: first),
          ], scope),
        ).plainText,
        '[Staff] Builder',
      );
    },
  );

  test(
    'nametag permissions gate wearer and choose highest matching variant',
    () {
      final GlossNametagDoc doc = buildDefaultGlossNametag();
      expect(
        resolveNametagPreview(doc, identityContext('Builder', <String>{})),
        isNull,
      );
      final GlossConditionContext scope = identityContext('Builder', <String>{
        'gloss.nametag.default',
        'gloss.nametag.staff',
      });
      expect(resolveNametagPreview(doc, scope)?.prefix, '&c[Staff] ');
      doc.variants.add(
        GlossNametagVariant(
          id: 'higher',
          priority: 20,
          presentation: GlossNametagPresentation(prefix: '&6[Guide] '),
        )..permission = 'gloss.nametag.staff',
      );
      expect(resolveNametagPreview(doc, scope)?.prefix, '&6[Guide] ');
      doc.variants.last.when = 'false';
      expect(resolveNametagPreview(doc, scope)?.prefix, '&c[Staff] ');
      doc.extras['show'] = false;
      expect(resolveNametagPreview(doc, scope), isNull);
    },
  );

  test('nameplate permission rules survive export', () {
    final GlossNameplateDoc doc = buildDefaultGlossNameplate();
    doc.select.permission = 'ranks.member';
    doc.variants.add(
      GlossNameplateVariant(
        id: 'staff',
        priority: 10,
        presentation: GlossNameplatePresentation(
          lines: <GlossNameplateLine>[
            GlossNameplateLine(text: 'Staff {{ subject.name }}'),
          ],
        ),
      )..permission = 'ranks.staff',
    );
    final GlossNameplateDoc decoded = decodeGlossNameplateDoc(
      encodeGlossNameplateDoc(doc),
    );
    expect(decoded.select.permission, 'ranks.member');
    expect(decoded.variants.single.permission, 'ranks.staff');
  });

  test('omitted nametag selection and variant conditions are active', () {
    final GlossNametagDoc doc = decodeGlossNametagDoc('''
      {"schemaVersion":1,"revision":1,"presentation":{"prefix":"Member "},
       "variants":[{"id":"staff","permission":"ranks.staff","presentation":{"prefix":"Staff "}}]}
    ''');
    expect(
      resolveNametagPreview(
        doc,
        identityContext('Builder', <String>{}),
      )?.prefix,
      'Member ',
    );
    expect(
      resolveNametagPreview(
        doc,
        identityContext('Builder', <String>{'ranks.staff'}),
      )?.prefix,
      'Staff ',
    );
  });
}

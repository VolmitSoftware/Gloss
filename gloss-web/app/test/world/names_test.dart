import 'package:block_stage/block_stage.dart';
import 'package:gloss_editor/kinds/nameplate/nameplate_spec.dart';
import 'package:gloss_editor/kinds/nameplate/shown_name.dart';
import 'package:gloss_editor/kinds/nametag/nametag_spec.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/session/document_view.dart';
import 'package:gloss_editor/stage/sample.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'world_reading.dart';

Future<ScreenDriver> _plate({
  double width = 1440,
  bool touch = false,
  EditorMode? mode,
}) => openKind(
  WorkspaceDocKind.nameplate,
  width: width,
  touch: touch,
  mode: mode,
);

Future<ScreenDriver> _tag({double width = 1440, bool touch = false}) =>
    openKind(WorkspaceDocKind.nametag, width: width, touch: touch);

const int _red = 0xFFFF5555;

void main() {
  group('nameplate', () {
    test('a player with the plate over the head', () async {
      final ScreenDriver screen = await _plate();
      expect(screen.figure('player'), isNotNull);
      expect(screen.lines('over'), <String>['Builder', '||||||||||']);
      expect(screen.written('over')?.place.y, closeTo(2.1, .001));
      screen.page.mustBeSound();
    });

    test('a line shows by its condition', () async {
      final ScreenDriver screen = await _plate();
      await screen.sample((Sample sample) => sample.health = 20);
      expect(screen.lines('over'), <String>['Builder']);
    });

    test('the health bar has the signs and segments of the look', () async {
      final ScreenDriver screen = await _plate();
      await screen.write('presentation.lines', <Object?>[
        <String, Object?>{'text': '{bar} {health}/{max_health}'},
      ]);
      await screen.write('presentation.healthSegments', 4);
      await screen.write('presentation.healthBar.glyph', '#');
      await screen.write('presentation.healthBar.emptyGlyph', '-');
      await screen.sample((Sample sample) => sample.health = 7.5);
      expect(screen.lines('over'), <String>['##-- 7.5/20']);
    });

    test('the first relation that fits colors the plate', () async {
      final ScreenDriver screen = await _plate();
      int colour() => screen.written('over')!.rows.first.first.colour;
      expect(colour(), isNot(_red));
      await screen.sample(
        (Sample sample) => sample.permissions = <String>{'server.staff'},
      );
      expect(colour(), _red);
    });

    test('a setting that hides it is named', () async {
      final ScreenDriver screen = await _plate();
      Future<void> hiddenBy(SampleSwitch state, String setting) async {
        await screen.own(state, true);
        expect(screen.shows('Hidden by "$setting".'), isTrue, reason: setting);
        await screen.own(state, false);
        expect(screen.shows('Hidden by "$setting".'), isFalse);
      }

      await hiddenBy(NameplateSpec.invisible, 'Hide invisible players');
      await screen.sample((Sample sample) => sample.sneaks = true);
      expect(screen.shows('Hidden by "Hide while sneaking".'), isTrue);
      // He stands there all the same, only lower and without it.
      expect(screen.figure('player'), isNotNull);
      expect(screen.thing('over'), isNull);
      await screen.sample((Sample sample) => sample.sneaks = false);
      await screen.sample(
        (Sample sample) => sample.gameMode = SampleGameMode.spectator,
      );
      expect(screen.shows('Hidden by "Hide spectators".'), isTrue);
      await screen.sample((Sample sample) => sample.reset());

      await screen.write('presentation.includeNpcs', false);
      await hiddenBy(NameplateSpec.npc, 'Include NPCs');

      // Shown again, an invisible player is not drawn, only the plate.
      await screen.write('presentation.hideInvisible', false);
      await screen.own(NameplateSpec.invisible, true);
      expect(screen.lines('over'), contains('Builder'));
      expect(screen.figure('player'), isNull);
    });

    test('from behind it is the own plate', () async {
      final ScreenDriver screen = await _plate();
      await screen.press('View');
      await screen.press('From behind');
      expect(screen.shows('Hidden by "Show own plate".'), isTrue);
      expect(screen.thing('over'), isNull);
      await screen.write('presentation.showSelf', true);
      expect(screen.lines('over'), contains('Builder'));
    });

    test('a press makes him sneak, the second button hits him', () async {
      final ScreenDriver screen = await _plate();
      await screen.write('presentation.hideSneaking', false);
      await screen.see();
      await screen.pressOn('player');
      expect(screen.written('over')?.place.y, closeTo(1.8, .001));
      screen.page.run(screen.session.playback.pause);
      await screen.pressOn('player', second: true);
      await screen.write('presentation.lines', <Object?>[
        <String, Object?>{'text': '{health}'},
      ]);
      expect(screen.lines('over'), <String>[
        '${screen.session.sample.health.round() - 3}',
      ]);
    });

    test('a press on a line opens it, a drag moves the plate', () async {
      final ScreenDriver screen = await _plate();
      await screen.see();
      await screen.pressOn('over');
      expect(screen.session.ui.part.group, 'looks');
      expect(screen.session.ui.part.key, LookSpec.defaultKey);
      await screen.pull('over', y: -40);
      expect(screen.value('presentation.offset')! as num, greaterThan(.3));
      await screen.undo();
      expect(screen.value('presentation.offset'), .3);

      // In the view of a player it belongs to the game.
      await screen.press('Player');
      expect(screen.written('over')!.pressable, isFalse);
    });

    test('an edit leaves the rest of the file as it was', () async {
      final ScreenDriver screen = await _plate();
      await screen.write('presentation.custom', 'kept');
      final Object? revision = screen.value('revision');
      await screen.openPart(const PartRef('looks', LookSpec.defaultKey));
      await screen.edit('Health segments', '23');
      await screen.type('Health segments', '99');
      expect(screen.shows('At most 40'), isTrue);
      await screen.leave();
      expect(screen.value('presentation.healthSegments'), 23);
      // The library has a folder of that name.
      await screen.press('Players 1 set');
      await screen.press('Show own plate');
      await screen.press('Hide invisible players');
      expect(screen.value('presentation.showSelf'), isTrue);
      expect(screen.value('presentation.hideInvisible'), isFalse);
      expect(screen.value('presentation.hideSpectator'), isNull);
      expect(screen.value('presentation.custom'), 'kept');
      expect(screen.value('revision'), revision);
    });

    test('a new look is a copy that asks for a permission', () async {
      final ScreenDriver screen = await _plate();
      await screen.addPart('looks');
      expect(screen.value('variants[0].id'), 'rank-1');
      expect(screen.value('variants[0].permission'), 'gloss.nameplate.rank1');
      expect(screen.value('variants[0].priority'), 10);
      expect(
        screen.value('variants[0].presentation.lines'),
        screen.value('presentation.lines'),
      );
      expect(screen.shows('rank-1'), isTrue);

      await screen.write('variants[0].presentation.lines', <Object?>[
        <String, Object?>{'text': 'Rank'},
      ]);
      expect(screen.lines('over'), <String>['Rank']);
      await screen.openPart(PartRef.document);
      expect(screen.lines('over').first, 'Builder');
      await screen.sample(
        (Sample sample) =>
            sample.permissions = <String>{'gloss.nameplate.rank1'},
      );
      expect(screen.lines('over'), <String>['Rank']);
      expect(screen.shows('rank-1, by its condition'), isTrue);
    });

    test('the camera follows a plate that goes up', () async {
      final ScreenDriver screen = await _plate();
      await screen.see();
      final double before = screen.world.orbit.goal.y;
      await screen.write('presentation.offset', 6);
      expect(screen.world.orbit.goal.y, greaterThan(before + 2));
    });

    test('its page leaves the values of Default to Default', () async {
      for (final ScreenDriver screen in <ScreenDriver>[
        await _plate(),
        await _tag(),
      ]) {
        expect(screen.shows('Other keys'), isFalse);
      }
    });

    test('relations are rows that open', () async {
      final ScreenDriver screen = await _plate();
      await screen.openPart(const PartRef('looks', LookSpec.defaultKey));
      await screen.pressGroup('Relations');
      await screen.press('Add relation');
      expect(screen.value('presentation.relations'), hasLength(2));
      await screen.edit('Color code', '&b');
      expect(screen.value('presentation.relations[1].color'), '&b');
      await screen.undo();
      await screen.undo();
      expect(screen.value('presentation.relations'), hasLength(1));
      screen.page.mustBeSound();
    });

    test('Simple leaves out Display style and the health bar signs', () async {
      final ScreenDriver screen = await _plate(mode: EditorMode.simple);
      await screen.openPart(const PartRef('looks', LookSpec.defaultKey));
      expect(screen.shows('Health segments'), isTrue);
      for (final String hidden in const <String>[
        'Display style',
        'Box decoration',
        'Health bar',
      ]) {
        expect(screen.shows(hidden), isFalse, reason: hidden);
      }
    });

    test('on a phone', () async {
      final ScreenDriver screen = await _plate(width: 390, touch: true);
      expect(screen.lines('over').first, 'Builder');
      await screen.openPart(const PartRef('looks', LookSpec.defaultKey));
      await screen.press('Properties');
      await screen.edit('Offset', '1');
      expect(screen.value('presentation.offset'), 1);
      screen.page.mustBeSound();
    });
  });

  group('nametag', () {
    test('says which permission is missing, and gives it', () async {
      final ScreenDriver screen = await _tag();
      // The person of the sample comes with what the open document asks for.
      expect(screen.lines('over'), <String>['[default] Builder']);
      await screen.sample((Sample sample) => sample.permissions = <String>{});
      expect(
        screen.shows('The sample lacks the permission gloss.nametag.default.'),
        isTrue,
      );
      await screen.press('Add permission');
      expect(screen.lines('over'), <String>['[default] Builder']);
      expect(screen.session.sample.permissions, <String>{
        'gloss.nametag.default',
      });
      screen.page.mustBeSound();
    });

    test('an open look shows without its permission', () async {
      final ScreenDriver screen = await _tag();
      await screen.openPart(const PartRef('looks', 'staff'));
      expect(screen.lines('over'), <String>['[Staff] Builder *']);
      await screen.edit('Prefix', '&b[Crew] ');
      expect(screen.lines('over'), <String>['[Crew] Builder *']);
      expect(screen.value('presentation.prefix'), '&7[{{ subject.group }}] ');
    });

    test('nobody sees his own name, and through walls it is dark', () async {
      final ScreenDriver screen = await _tag();
      final WorldText name = screen.written('over')!;
      expect(name.tag, isTrue);
      expect(name.place.y, closeTo(1.8 + .5, .001));
      await screen.press('View');
      await screen.press('From behind');
      expect(screen.thing('over'), isNull);
      expect(screen.shows('Nobody sees his own name.'), isTrue);
    });

    test('Name visibility hides it from other teams', () async {
      final ScreenDriver screen = await _tag();
      await screen.openPart(const PartRef('looks', LookSpec.defaultKey));
      await screen.choose('Name visibility', 'Hide for other teams');
      expect(
        screen.value('presentation.nameTagVisibility'),
        'hide_for_other_teams',
      );
      expect(screen.shows('Hidden by "Name visibility".'), isTrue);
      await screen.own(NametagSpec.sameTeam, true);
      expect(screen.lines('over'), <String>['[default] Builder']);

      await screen.choose('Name visibility', 'Hide for own team');
      expect(screen.shows('Hidden by "Name visibility".'), isTrue);
    });

    test('on a phone', () async {
      final ScreenDriver screen = await _tag(width: 390, touch: true);
      await screen.openPart(const PartRef('looks', LookSpec.defaultKey));
      await screen.press('Properties');
      await screen.edit('Suffix', '&e!');
      expect(screen.value('presentation.suffix'), '&e!');
      screen.page.mustBeSound();
    });
  });

  test(
    'somebody else is the subject, seen by the person of the sample',
    () async {
      final ScreenDriver screen = await _plate();
      await screen.sample((Sample sample) {
        sample
          ..permissions = <String>{'server.staff'}
          ..world = 'nether';
      });
      final Sample other = Sample()
        ..name = 'Farmer'
        ..groups = <String>{'vip'}
        ..health = 5;
      final NameSubject subject = NameSubject(
        screen.session.stageContext!,
        who: other,
        health: 5,
      );
      expect(subject.scope.variable('subject.username'), 'Farmer');
      expect(subject.scope.variable('subject.group'), 'vip');
      expect(subject.health, 5);
      expect(
        subject.scope.variable('viewer.world'),
        NameSubject(screen.session.stageContext!).scope
            .variable('viewer.world'),
      );
      expect(
        subject.scope.permissionsByRole['viewer'],
        contains('server.staff'),
      );
      expect(subject.scope.permissionsByRole['subject'], isEmpty);
      expect(subject.scope.variable('viewer.uuid'), 'sample-viewer');
    },
  );
}

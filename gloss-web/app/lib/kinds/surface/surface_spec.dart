import 'package:arcane_ui/arcane_ui.dart' show ArcaneIcon, Widget;

import '../../model/gloss_surface.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/parts_row.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/shared_groups.dart';
import '../../property/specs.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../../value/value_rows.dart';
import '../scoreboard/game_rows.dart';
import 'surface_stage.dart';

const JsonPath _kind = JsonPath('surface');

/// The surface of the document. The server refuses an unknown one, and the
/// stage draws an action bar for it.
String _surfaceOf(PropertyContext context) =>
    switch (context.document.read(_kind)) {
      final String surface when glossSurfaceKinds.contains(surface) => surface,
      _ => glossSurfaceKindActionbar,
    };

bool _isActionBar(PropertyContext context) =>
    _surfaceOf(context) == glossSurfaceKindActionbar;
bool _isBossBar(PropertyContext context) =>
    _surfaceOf(context) == glossSurfaceKindBossbar;
bool _isTitle(PropertyContext context) =>
    _surfaceOf(context) == glossSurfaceKindTitle;
bool _hasTitle(PropertyContext context) => !_isActionBar(context);

const JsonPath _repeat = JsonPath('repeatTicks');
bool _repeats(PropertyContext look) =>
    look.text(const JsonPath('trigger')) == 'repeat' || look.isWritten(_repeat);

final class SurfaceSpec extends KindSpec {
  const SurfaceSpec();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.surface;

  @override
  PageSpec get page => _page;
  static final PageSpec _page = PageSpec(<GroupSpec>[
    const GroupSpec(
      id: 'surface',
      label: Words('Surface'),
      open: true,
      rows: <RowSpec>[
        ChoiceRow(
          _kind,
          Words('Type'),
          options: <Choice>[
            (glossSurfaceKindActionbar, Words('Action bar')),
            (glossSurfaceKindBossbar, Words('Boss bar')),
            (glossSurfaceKindTitle, Words('Title card')),
          ],
        ),
        TextRow(
          JsonPath('group'),
          Words('Bossbar group'),
          code: true,
          shownWhen: _isBossBar,
        ),
      ],
    ),
    partsOnPage(_looks.group),
    for (final PartGroup events in _parts) partsOnPage(events),
    selectionGroup,
    const GroupSpec(
      id: 'delivery',
      label: Words('Delivery'),
      rows: <RowSpec>[
        SwitchRow(JsonPath('automatic'), Words('Automatic selection')),
        ChoiceRow(
          JsonPath('delivery.mode'),
          Words('Busy-slot behavior'),
          options: <Choice>[
            ('queue', Words('Queue')),
            ('replace', Words('Replace')),
            ('drop', Words('Drop')),
          ],
        ),
        ChoiceRow(
          JsonPath('delivery.preempt'),
          Words('Preemption'),
          options: <Choice>[
            ('higher', Words('Higher priority')),
            ('always', Words('Always')),
            ('never', Words('Never')),
          ],
        ),
        NumberRow(
          JsonPath('delivery.maxPending'),
          Words('Queue capacity'),
          rule: NumberRule(min: 1, max: 256, whole: true),
        ),
        ChoiceRow(
          JsonPath('delivery.overflow'),
          Words('Full queue'),
          options: <Choice>[
            ('reject', Words('Reject new')),
            ('drop-oldest', Words('Drop oldest')),
          ],
        ),
        ChoiceRow(
          JsonPath('delivery.deduplicate'),
          Words('Deduplication'),
          options: <Choice>[
            ('none', Words('Off')),
            ('purpose', Words('Same purpose')),
            ('content', Words('Same content')),
          ],
        ),
        TimeRow(
          JsonPath('delivery.cooldownTicks'),
          Words('Cooldown'),
          rule: NumberRule(min: 0, max: 72000, whole: true),
        ),
        TimeRow(
          JsonPath('delivery.expireTicks'),
          Words('Queue expiration'),
          rule: NumberRule(min: 1, max: 72000, whole: true),
        ),
      ],
    ),
    visibilityGroup,
    inheritanceGroup,
  ]);

  @override
  LookSpec? get looks => _looks;
  static const LookSpec _looks = LookSpec(
    page: PageSpec(<GroupSpec>[
      GroupSpec(
        id: 'text',
        label: Words('Content'),
        open: true,
        rows: <RowSpec>[
          TextRow(
            JsonPath('text'),
            Words('Text'),
            preview: true,
            placeholder: Words('&7Welcome, &f{{ player.name }}'),
            shownWhen: _isActionBar,
          ),
          TextRow(
            JsonPath('title'),
            Words('Title'),
            preview: true,
            placeholder: Words('&d&lWELCOME BACK'),
            shownWhen: _hasTitle,
          ),
          TextRow(
            JsonPath('subtitle'),
            Words('Subtitle'),
            preview: true,
            placeholder: Words('&7{{ viewer.name }}'),
            shownWhen: _isTitle,
          ),
        ],
      ),
      GroupSpec(
        id: 'bar',
        label: Words('Boss bar'),
        open: true,
        shownWhen: _isBossBar,
        rows: <RowSpec>[
          ExpressionRow(
            JsonPath('progress'),
            Words('Progress'),
            result: ExpressionKind.number,
          ),
          ChoiceRow(
            JsonPath('color'),
            Words('Color'),
            options: <Choice>[
              ('pink', Words('Pink')),
              ('blue', Words('Blue')),
              ('red', Words('Red')),
              ('green', Words('Green')),
              ('yellow', Words('Yellow')),
              ('purple', Words('Purple')),
              ('white', Words('White')),
            ],
          ),
          ChoiceRow(
            JsonPath('style'),
            Words('Notch style'),
            options: <Choice>[
              ('solid', Words('Solid')),
              ('segmented_6', Words('6 notches')),
              ('segmented_10', Words('10 notches')),
              ('segmented_12', Words('12 notches')),
              ('segmented_20', Words('20 notches')),
            ],
          ),
          ChipsRow(
            JsonPath('flags'),
            Words('Sky and music'),
            options: <Choice>[
              ('darken_sky', Words('Darken sky')),
              ('play_boss_music', Words('Boss music')),
              ('create_fog', Words('Create fog')),
            ],
          ),
        ],
      ),
      GroupSpec(
        id: 'timing',
        label: Words('Fade timing'),
        open: true,
        shownWhen: _isTitle,
        rows: <RowSpec>[
          TimeRow(JsonPath('fadeInTicks'), Words('Fade in'), rule: _fade),
          TimeRow(JsonPath('stayTicks'), Words('Stay'), rule: _fade),
          TimeRow(JsonPath('fadeOutTicks'), Words('Fade out'), rule: _fade),
          ChoiceRow(
            JsonPath('trigger'),
            Words('Trigger'),
            options: <Choice>[
              ('select', Words('When selected')),
              ('once', Words('Once')),
              ('repeat', Words('Repeat')),
            ],
          ),
          TimeRow(
            _repeat,
            Words('Repeat every'),
            rule: NumberRule(min: 1, max: 72000, whole: true, optional: true),
            shownWhen: _repeats,
          ),
        ],
      ),
      GroupSpec(
        id: 'placement',
        label: Words('Placement'),
        rows: <RowSpec>[
          ChipsRow(
            JsonPath('slots'),
            Words('Slots'),
            options: <Choice>[
              ('left', Words('Left')),
              ('center', Words('Center')),
              ('right', Words('Right')),
            ],
          ),
          ChoiceRow(
            JsonPath('priority'),
            Words('Compositor lane'),
            options: <Choice>[
              ('ambient', Words('Ambient')),
              ('notice', Words('Notice')),
              ('status', Words('Status')),
              ('progress', Words('Progress')),
              ('interactive', Words('Interactive')),
              ('modal', Words('Modal')),
              ('pinned', Words('Pinned')),
            ],
          ),
          TimeRow(
            JsonPath('ttlTicks'),
            Words('Lifetime'),
            rule: NumberRule(min: 1, max: 1200, whole: true, optional: true),
          ),
        ],
      ),
    ]),
  );

  static const NumberRule _fade = NumberRule(min: 0, max: 1200, whole: true);

  static const JsonPath _eventList = JsonPath('on');
  static const JsonPath _trigger = JsonPath('trigger');
  static const JsonPath _every = JsonPath('everyTicks');

  /// By the name that the document has for them.
  static const Map<String, Words> eventNames = <String, Words>{
    'join': Words('Join'),
    'interval': Words('Interval'),
    'world_change': Words('World change'),
    'server_change': Words('Server change'),
  };

  @override
  List<PartGroup> get parts => _parts;
  static final List<PartGroup> _parts = <PartGroup>[
    PartGroup(
      id: 'events',
      label: const Words('Events'),
      list: _eventList,
      line: (PropertyContext event) {
        final Object? trigger = event.value(_trigger);
        return PartLine(
          eventNames[trigger]?.text ?? '${trigger ?? ''}',
          icon: ArcaneIcon.zap,
        );
      },
      page: (PropertyContext _) => _event,
      add: <PartAdd>[
        PartAdd.by(
          const Words('Event'),
          run: (PropertyContext document) {
            final int count = switch (document.value(_eventList)) {
              final List<Object?> events => events.length,
              _ => 0,
            };
            if (count >= 64) return listIsFull(document, 64);
            final String? refused = document.document.insert(
              _eventList,
              count,
              const <String, Object?>{'trigger': 'join'},
              step: 'add event',
            );
            if (refused == null) return '$count';
            document.session.messages.problem(refused);
            return null;
          },
        ),
      ],
    ),
  ];

  static const PageSpec _event = PageSpec(<GroupSpec>[
    GroupSpec(
      id: 'event',
      label: Words('Event'),
      open: true,
      rows: <RowSpec>[
        ChoiceRow(
          _trigger,
          Words('Event'),
          menu: true,
          options: <Choice>[
            ('join', Words('Join')),
            ('interval', Words('Interval')),
            ('world_change', Words('World change')),
            ('server_change', Words('Server change')),
          ],
          onWrite: _pickEvent,
        ),
        TimeRow(
          _every,
          Words('Interval'),
          rule: NumberRule(min: 1, max: 1728000, whole: true),
          shownWhen: _hasInterval,
        ),
        TimeRow(
          JsonPath('delayTicks'),
          Words('Delay'),
          rule: NumberRule(min: 0, max: 72000, whole: true, optional: true),
        ),
        ConditionRow(JsonPath('when'), Words('Condition'), advanced: true),
      ],
    ),
  ]);

  static bool _hasInterval(PropertyContext event) =>
      event.value(_trigger) == 'interval' || event.isWritten(_every);

  /// Only an interval has a length. Keys that Gloss does not know stay.
  static String? _pickEvent(PropertyContext event, Object? trigger) {
    final Object? written = event.value(JsonPath.document);
    if (trigger is! String || written is! Map<String, Object?>) return null;
    final Map<String, Object?> next = <String, Object?>{
      ...written,
      'trigger': trigger,
    };
    if (trigger != 'interval') {
      next.remove('everyTicks');
    } else if (next['everyTicks'] == null) {
      next['everyTicks'] = 20;
    }
    return event.document.write(event.root, next, step: 'change event');
  }

  @override
  Widget stage(PropertyContext context) => SurfaceStage(context);
}

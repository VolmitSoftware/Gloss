import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../frame/kit_words.dart';
import '../l10n/hui_localizations.dart';
import '../property/rows/edit_field.dart';
import '../property/rows/number_rows.dart';
import '../property/specs.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/watch.dart';
import '../state/notifier.dart';
import '../state/workspace.dart' show WorkspaceDocKind;
import 'sample.dart';
import 'sample_world_rows.dart';

/// Opens the person that every stage is drawn for.
class SampleButton extends StatelessWidget {
  const SampleButton({super.key});

  /// So that an empty stage can open it: `session.focus(SampleButton.id)`.
  static const String id = 'sample-button';

  @override
  Widget build(BuildContext context) => WorkPopover(
    label: huiText('Sample'),
    width: 340,
    closeLabel: huiText('Close'),
    position: FloatingPosition.bottomStart,
    trigger: Button.ghost(
      id: id,
      label: huiText('Sample'),
      icon: ArcaneIcon.user(size: IconSize.sm),
      size: ButtonSize.sm,
    ),
    builder: (VoidCallback _) => const SampleRows(),
  );
}

/// The settings of the sample, with the ones that only the open kind needs at
/// the end.
class SampleRows extends StatelessWidget {
  const SampleRows({super.key});

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    final Sample sample = session.sample;
    return Watch<int>(
      on: <Listenable>[sample],
      pick: () => sample.revision,
      builder: (BuildContext context, int _) {
        final KindSpec? spec = session.ui.inWorld ? null : session.spec;
        return StyledBox(
          styles: const <BoxStyle>[
            BoxStyle(
              display: BoxDisplay.flex,
              direction: FlexDirection.column,
              maxHeight: Length.dvh(70),
              overflowY: BoxOverflow.auto,
            ),
          ],
          children: <Widget>[
            WorkProperties(
              children: <Widget>[
                _text(
                  'name',
                  huiText('Name'),
                  sample.name,
                  (String text) => sample.name = text,
                ),
                _text(
                  'groups',
                  huiText('Groups'),
                  sample.groups.join(', '),
                  (String text) => sample.groups = _names(text),
                ),
                _text(
                  'permissions',
                  huiText('Permissions'),
                  sample.permissions.join(', '),
                  (String text) => sample.permissions = _names(text),
                ),
                _text(
                  'world',
                  huiText('World'),
                  sample.world,
                  (String text) => sample.world = text,
                ),
                _number(
                  'health',
                  huiText('Health'),
                  sample.health,
                  (double value) => sample.health = value,
                  NumberRule(min: 0, max: sample.maxHealth, decimals: 1),
                ),
                _number(
                  'max-health',
                  huiText('Max health'),
                  sample.maxHealth,
                  (double value) => sample.maxHealth = value,
                  const NumberRule(min: 1, max: 2048, decimals: 1),
                ),
                _number(
                  'level',
                  huiText('Level'),
                  sample.level.toDouble(),
                  (double value) => sample.level = value.round(),
                  const NumberRule(min: 0, max: 21863, whole: true),
                ),
                _number(
                  'ping',
                  huiText('Ping'),
                  sample.ping.toDouble(),
                  (double value) => sample.ping = value.round(),
                  const NumberRule(min: 0, max: 99999, whole: true),
                  unit: 'ms',
                ),
                WorkProperty(
                  label: huiText('Game mode'),
                  controlId: 'sample-game-mode',
                  control: ArcaneSelect(
                    id: 'sample-game-mode',
                    ariaLabel: huiText('Game mode'),
                    value: sample.gameMode.name,
                    options: <ArcaneSelectOption>[
                      for (final SampleGameMode mode in SampleGameMode.values)
                        ArcaneSelectOption(
                          label: mode.label.text,
                          value: mode.name,
                        ),
                    ],
                    onChanged: (String? name) => sample.gameMode =
                        SampleGameMode.values.byName(name ?? 'survival'),
                  ),
                ),
                TimeOfDayRow(sample),
                if (sampleHasDistance(spec?.kind)) DistanceRow(sample),
                if (sampleSneaks(spec?.kind))
                  _switch(
                    'sneaks',
                    huiText('Sneaking'),
                    sample.sneaks,
                    (bool sneaks) => sample.sneaks = sneaks,
                  ),
                _number(
                  'online',
                  huiText('Online'),
                  sample.online.toDouble(),
                  (double value) => sample.online = value.round(),
                  const NumberRule(min: 0, max: 1000000, whole: true),
                ),
                _number(
                  'max-online',
                  huiText('Max online'),
                  sample.maxOnline.toDouble(),
                  (double value) => sample.maxOnline = value.round(),
                  const NumberRule(min: 0, max: 1000000, whole: true),
                ),
                if (spec != null)
                  for (final SampleRow row in spec.sampleRows)
                    if ((session.advanced || !row.advanced) &&
                        (row.within == null ||
                            sample.extra<bool>(spec.kind, row.within!)))
                      _own(session, spec.kind, row),
              ],
            ),
            StyledBox(
              styles: const <BoxStyle>[
                BoxStyle(
                  display: BoxDisplay.flex,
                  justify: BoxAlign.end,
                  padding: Insets.all(Length.px(8)),
                ),
              ],
              children: <Widget>[
                Button.outline(
                  label: huiText('Reset sample'),
                  size: ButtonSize.sm,
                  disabled: sample.isDefault,
                  onPressed: sample.reset,
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  static Set<String> _names(String text) => <String>{
    for (final String name in text.split(','))
      if (name.trim().isNotEmpty) name.trim(),
  };

  static Widget _text(
    String id,
    String label,
    String value,
    void Function(String text) write, {
    String? placeholder,
    String? Function(String text)? check,
  }) => _TextRow(
    id: 'sample-$id',
    label: label,
    value: value,
    placeholder: placeholder,
    onText: (String text) {
      final String? refused = check?.call(text);
      if (refused == null) write(text);
      return refused;
    },
  );

  static Widget _number(
    String id,
    String label,
    double value,
    void Function(double value) write,
    NumberRule rule, {
    String? unit,
  }) => WorkProperty(
    label: label,
    controlId: 'sample-$id',
    control: NumberField(
      id: 'sample-$id',
      label: label,
      value: value,
      rule: rule,
      unit: unit,
      onWrite: (double? next) {
        if (next != null) write(next);
        return null;
      },
    ),
  );

  static Widget _switch(
    String id,
    String label,
    bool value,
    ValueChanged<bool> write,
  ) => WorkProperty(
    label: label,
    controlId: 'sample-$id',
    control: ToggleSwitch(
      states: KitWords.onOff,
      id: 'sample-$id',
      label: '',
      ariaLabel: label,
      value: value,
      onChanged: write,
    ),
  );

  static Widget _own(
    EditorSession session,
    WorkspaceDocKind kind,
    SampleRow row,
  ) {
    final Sample sample = session.sample;
    void write(Object? value) => sample.setExtra(kind, row, value);
    final String id = 'own-${row.id}';
    switch (row) {
      case SampleText():
        return _text(
          id,
          row.label.text,
          sample.extra<String>(kind, row),
          write,
          placeholder: row.placeholder?.text,
          check: row.check,
        );
      case SampleFact():
        return WorkProperty(
          label: row.label.text,
          control: StyledBox.text(
            row.read(session),
            styles: const <BoxStyle>[
              BoxStyle(
                minWidth: Length.zero,
                wordBreaking: WordBreaking.anywhere,
              ),
            ],
          ),
        );
      case SampleNumber():
        return _number(
          id,
          row.label.text,
          sample.extra<double>(kind, row),
          write,
          NumberRule(
            min: row.min,
            max: row.max,
            decimals: row.decimals,
            whole: row.decimals == 0,
          ),
          unit: row.unit?.text,
        );
      case SampleSwitch():
        return _switch(
          id,
          row.label.text,
          sample.extra<bool>(kind, row),
          write,
        );
      case SampleChoice():
        return WorkProperty(
          label: row.label.text,
          controlId: 'sample-$id',
          control: ArcaneSelect(
            id: 'sample-$id',
            ariaLabel: row.label.text,
            value: sample.extra<String>(kind, row),
            options: <ArcaneSelectOption>[
              for (final (String value, Words label) in row.options)
                ArcaneSelectOption(label: label.text, value: value),
            ],
            onChanged: write,
          ),
        );
    }
  }
}

class _TextRow extends StatefulWidget {
  const _TextRow({
    required this.id,
    required this.label,
    required this.value,
    required this.placeholder,
    required this.onText,
  });

  final String id, label, value;
  final String? placeholder;
  final String? Function(String text) onText;

  @override
  State<_TextRow> createState() => _TextRowState();
}

class _TextRowState extends State<_TextRow> {
  String? _refused;

  @override
  Widget build(BuildContext context) => WorkProperty(
    label: widget.label,
    controlId: widget.id,
    problem: _refused,
    control: EditField(
      id: widget.id,
      label: widget.label,
      value: widget.value,
      placeholder: widget.placeholder,
      // Names and lists are read when they are whole.
      whenLeft: true,
      onRefused: (String? reason) => setState(() => _refused = reason),
      onText: (String text) => widget.onText(text.trim()),
    ),
  );
}

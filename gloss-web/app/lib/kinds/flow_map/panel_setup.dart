import 'dart:async';
import 'dart:convert';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../l10n/hui_localizations.dart';
import '../../logic/world/panel_place.dart';
import '../../model/runtime_panel_definition.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/specs.dart';
import '../../state/editor_store.dart';
import '../../state/workspace.dart' show newWorkspaceUuid;
import '../../value/catalog.dart';
import '../../value/name_field.dart';
import '../../value/name_source.dart';
import 'panel_document.dart';

/// Makes the world panel of a flow map, or takes one from a file.
final class PanelSetupRow extends RowSpec {
  const PanelSetupRow() : super(JsonPath.document, const Words('World panel'));

  @override
  List<JsonPath> get paths => const <JsonPath>[];

  @override
  Object? watch(PropertyContext context) => context.locked;

  @override
  Widget build(PropertyContext context) => _Setup(context);
}

class _Setup extends StatefulWidget {
  const _Setup(this.context);

  final PropertyContext context;

  @override
  State<_Setup> createState() => _SetupState();
}

enum _Field { menu, id, worldKey, worldUuid }

class _SetupState extends State<_Setup> {
  late String _menu = panelMenus(_store).firstOrNull ?? '';
  String _id = 'panel', _worldKey = 'minecraft:overworld', _worldUuid = '';

  /// Said once somebody asked for the panel, and from then on while typing.
  bool _asked = false;

  /// What is wrong with the panel as a whole, or with the file.
  String? _problem;

  EditorStore get _store => widget.context.workspace.store;

  String? _wrong(_Field field) => !_asked
      ? null
      : switch (field) {
          _Field.menu =>
            panelMenus(_store).isEmpty
                ? huiText('Create a menu before creating a world panel.')
                : panelMenus(_store).contains(_menu)
                ? null
                : huiText('Choose a menu of this workspace.'),
          _Field.id => panelIdProblem(_id.trim()),
          _Field.worldKey => worldKeyProblem(_worldKey.trim()),
          _Field.worldUuid => worldUuidProblem(_worldUuid.trim()),
        };

  void _create() {
    setState(() {
      _asked = true;
      _problem = null;
    });
    if (_Field.values.any((_Field field) => _wrong(field) != null)) return;
    _save(
      RuntimePanelDefinition(
        schemaVersion: 1,
        id: _id.trim(),
        uuid: newWorkspaceUuid(),
        revision: 1,
        rootMenuId: _menu,
        transform: RuntimePanelTransform(
          worldKey: _worldKey.trim(),
          worldUuid: _worldUuid.trim(),
          x: 0,
          y: 64,
          z: 0,
          yaw: 0,
          pitch: 0,
          roll: 0,
          scale: 1,
        ),
        follow: const RuntimePanelFollow(
          mode: RuntimePanelFollowMode.none,
          targetPlayerUuid: null,
          rotation: RuntimePanelFollowRotation.fixed,
        ),
        visibility: const RuntimePanelVisibility(
          mode: RuntimePanelVisibilityMode.public,
          viewPermission: null,
          interactPermission: null,
          viewRange: panelViewRange,
          interactionRange: panelPressRange,
        ),
      ).toJson(),
    );
  }

  Future<void> _import() async {
    final Result<List<PageFile>>? picked = await widget.context.session.files
        ?.pick(accept: const <String>['.json', 'application/json']);
    final PageFile? file = picked != null && picked.ok
        ? picked.value?.firstOrNull
        : null;
    if (file == null) return;
    String? problem;
    try {
      final Object? raw = jsonDecode(await file.readText());
      if (raw is! Map<String, Object?>) {
        throw const FormatException('Expected a world-panel object.');
      }
      if (!mounted) return;
      _save(RuntimePanelDefinition.fromJson(raw).toJson());
      return;
    } on FormatException catch (error) {
      problem = huiText(error.message);
    } on Object {
      problem = huiText('Could not read that file');
    }
    if (mounted) setState(() => _problem = problem);
  }

  void _save(Map<String, Object?> board) {
    final String? problem =
        panelProblem(_store, board) ??
        panelTaken(_store, board) ??
        widget.context.document.writeAll(<JsonPath, Object?>{
          const JsonPath('runtimeBoardId'): board['id'],
          panelRoot: board,
        }, step: 'add world panel');
    if (mounted) setState(() => _problem = problem);
  }

  static const BoxStyle _column = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    minWidth: Length.zero,
  );
  static const BoxStyle _buttons = BoxStyle(
    display: BoxDisplay.flex,
    wrap: true,
    columnGap: Length.px(8),
    rowGap: Length.px(8),
    padding: Insets.symmetric(
      horizontal: Length.px(12),
      vertical: Length.px(8),
    ),
  );
  static const BoxStyle _said = BoxStyle(
    padding: Insets.symmetric(horizontal: Length.px(12)),
    fontSize: Length.rem(.75),
  );

  @override
  Widget build(BuildContext context) {
    final bool locked = widget.context.locked;
    return StyledBox(
      styles: const <BoxStyle>[_column],
      children: <Widget>[
        WorkProperties(
          children: <Widget>[
            WorkProperty(
              label: huiText('Root menu'),
              controlId: 'panel-new-menu',
              problem: _wrong(_Field.menu),
              control: NameField(
                id: 'panel-new-menu',
                label: huiText('Root menu'),
                source: NameSource(
                  widget.context.session,
                  widget.context.workspace,
                  Catalog.menus,
                ),
                value: _menu,
                locked: locked,
                onName: (String name) {
                  setState(() => _menu = name);
                  return null;
                },
              ),
            ),
            _text(
              _Field.id,
              huiText('Panel id'),
              _id,
              (String text) => _id = text,
            ),
            _text(
              _Field.worldKey,
              huiText('World key'),
              _worldKey,
              (String text) => _worldKey = text,
            ),
            _text(
              _Field.worldUuid,
              huiText('World UUID'),
              _worldUuid,
              (String text) => _worldUuid = text,
              placeholder: '00000000-0000-4000-8000-000000000000',
            ),
          ],
        ),
        if (_problem case final String problem)
          StyledBox.text(
            problem,
            semantics: const BoxSemantics(role: BoxRole.alert),
            styles: <BoxStyle>[
              _said,
              BoxStyle(color: WorkColors.of(context).inkOf(WorkTone.problem)),
            ],
          ),
        StyledBox(
          styles: const <BoxStyle>[_buttons],
          children: <Widget>[
            Button(
              label: huiText('Create world panel'),
              size: ButtonSize.sm,
              disabled: locked,
              onPressed: _create,
            ),
            Button.outline(
              label: huiText('Import world panel'),
              size: ButtonSize.sm,
              disabled: locked,
              onPressed: () => unawaited(_import()),
            ),
          ],
        ),
      ],
    );
  }

  Widget _text(
    _Field field,
    String label,
    String value,
    void Function(String text) keep, {
    String? placeholder,
  }) => WorkProperty(
    label: label,
    controlId: 'panel-new-${field.name}',
    problem: _wrong(field),
    control: WorkText(
      id: 'panel-new-${field.name}',
      label: label,
      value: value,
      placeholder: placeholder,
      code: true,
      readOnly: widget.context.locked,
      onChanged: (String text) => setState(() => keep(text)),
    ),
  );
}

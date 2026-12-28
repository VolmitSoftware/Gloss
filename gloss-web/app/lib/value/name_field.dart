import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../l10n/hui_localizations.dart';
import '../property/rows/held_texts.dart';
import '../stage/sprite_view.dart';
import 'name_source.dart';

/// A field for a name out of a [NameSource]. It lists what fits while
/// somebody types, with a picture where there is one.
class NameField extends StatefulWidget {
  const NameField({
    required this.source,
    required this.value,
    required this.onName,
    required this.label,
    this.id,
    this.placeholder,
    this.free = false,
    this.locked = false,
    this.adds = false,
    this.also = const <FoundName>[],
    this.onRefused,
    super.key,
  });

  final NameSource source;
  final String value;

  /// Takes a name, or an empty text when the field was emptied. Null when it
  /// was written, else why not.
  final String? Function(String name) onName;
  final String label;
  final String? id, placeholder;

  /// Whether a name that is in no list counts as well.
  final bool free;
  final bool locked;

  /// Whether the field is for one more name and so is empty again after each.
  final bool adds;

  /// Names that stand before the others, such as the variables of a loop.
  final List<FoundName> also;
  final ValueChanged<String?>? onRefused;

  @override
  State<NameField> createState() => _NameFieldState();
}

class _NameFieldState extends State<NameField> {
  final CaretControl _control = CaretControl();
  String? _draft;
  bool _focused = false, _refused = false, _writes = false;

  @override
  void didUpdateWidget(NameField oldWidget) {
    if (widget.value == oldWidget.value || _writes) return;
    // Somebody else changed it, such as Undo.
    _draft = null;
    _clear();
  }

  void _clear() {
    if (!_refused) return;
    _refused = false;
    final ValueChanged<String?>? told = widget.onRefused;
    if (told != null) {
      PageWindow.of(context).afterBuild(() => told(null));
    }
  }

  bool get _isOpen => widget.source.isOpen;

  String get _query => _draft ?? '';

  /// What was typed as the file writes it. Somebody can paste several names
  /// into the field that adds them.
  String _written(String text) => widget.adds
      ? <String>[
          for (final String name in text.split(','))
            if (widget.source.write(name) case final String one
                when one.isNotEmpty)
              one,
        ].join(',')
      : widget.source.write(text);

  List<FoundName> _found() {
    final String query = _query.trim();
    final List<FoundName> found = <FoundName>[
      for (final FoundName name in widget.also)
        if (name.value.toLowerCase().contains(query.toLowerCase())) name,
      ...widget.source.find(query),
    ];
    // The chosen name leads the list as long as nothing was typed.
    if (query.isEmpty && widget.value.isNotEmpty) {
      final int at = found.indexWhere(
        (FoundName name) => name.value == widget.value,
      );
      final FoundName own = at < 0
          ? FoundName(
              widget.value,
              picture: widget.source.pictureOf(widget.value),
            )
          : found.removeAt(at);
      found.insert(0, own);
    }
    return found;
  }

  List<WorkMatch<String>> _matches() {
    if (!_focused || widget.locked) return const <WorkMatch<String>>[];
    final List<FoundName> found = _found();
    final String typed = _written(_query);
    final bool offersTyped =
        widget.free &&
        typed.isNotEmpty &&
        !found.any((FoundName name) => name.value == typed);
    final WorkMatch<String> own = WorkMatch<String>(
      typed,
      huiText('Use "{name}"', <String, Object?>{'name': typed}),
    );
    return <WorkMatch<String>>[
      if (offersTyped && _isOpen) own,
      for (final FoundName name in found)
        WorkMatch<String>(
          name.value,
          name.value,
          note: name.note,
          detail: name.detail,
          leading: widget.source.hasPictures
              ? name.picture == null
                    ? const SizedBox(width: 20, height: 20)
                    : SpriteView(name.picture!, size: 20)
              : null,
        ),
      if (offersTyped && !_isOpen) own,
    ];
  }

  void _take(String name) {
    _writes = true;
    final String? reason = widget.onName(name);
    final PageWindow window = PageWindow.of(context);
    window.afterBuild(() => _writes = false);
    if (reason != null) {
      _refused = true;
      setState(() => _draft = name);
      widget.onRefused?.call(reason);
      return;
    }
    if (_refused) widget.onRefused?.call(null);
    _refused = false;
    setState(() => _draft = widget.adds ? null : name);
    if (!widget.adds) window.afterBuild(() => _control.select(name.length));
  }

  /// Takes what was typed, with Enter or when the field is left.
  void _finish({required bool left}) {
    final String? draft = _draft;
    if (draft == null || widget.locked) return;
    final String name = _written(draft);
    if (name == widget.value) {
      setState(() => _draft = null);
      return;
    }
    if (name.isEmpty) {
      if (widget.adds) {
        setState(() => _draft = null);
      } else {
        _take('');
      }
      return;
    }
    final bool known = widget.source.knows(name);
    if (known || widget.free && !(left && widget.adds && !_isOpen)) {
      _take(name);
    } else if (left) {
      // An unknown name waits for the plus.
      if (widget.adds) return;
      setState(() => _draft = null);
      _clear();
    } else {
      _refused = true;
      widget.onRefused?.call(
        huiText('No entry is called "{name}"', <String, Object?>{'name': name}),
      );
    }
  }

  void _focus(bool focused) {
    if (focused == _focused) return;
    if (!focused) {
      _finish(left: true);
      if (!mounted) return;
      setState(() {
        _focused = false;
        if (!_refused && !widget.adds) _draft = null;
      });
      return;
    }
    setState(() => _focused = true);
    // The next letter replaces the name, as in every list to pick from.
    if (widget.value.isNotEmpty && !widget.locked && !widget.adds) {
      PageWindow.of(context).afterBuild(() {
        if (mounted && _focused && _draft == null) {
          _control.select(0, caret: widget.value.length);
        }
      });
    }
  }

  bool _key(KeyPress press) {
    if (press.key != BoxKey.escape || _draft == null) return false;
    setState(() => _draft = null);
    if (_refused) widget.onRefused?.call(null);
    _refused = false;
    return true;
  }

  static const BoxStyle _line = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    columnGap: Length.px(6),
    grow: 1,
    minWidth: Length.zero,
  );

  @override
  Widget build(BuildContext context) {
    final NameSource source = widget.source;
    final String shown = _draft ?? widget.value;
    HeldTexts.note(context, widget.id, held: shown != widget.value);
    final String? picture = source.hasPictures && shown.isNotEmpty
        ? source.pictureOf(shown)
        : null;
    final Widget field = WorkSuggest<String>(
      key: const ValueKey<String>('field'),
      label: widget.label,
      word: _query,
      matches: _matches(),
      emptyLabel: widget.locked
          ? null
          : source.isLoading
          ? huiText('Loading')
          : huiText('Nothing matches'),
      onChosen: _take,
      countLabel: matchCount,
      builder: (KeyHandler onKey, BoxSemantics semantics) => WorkText(
        id: widget.id,
        label: widget.label,
        value: shown,
        control: _control,
        placeholder:
            widget.placeholder ??
            (source.isLoading ? huiText('Loading') : null),
        code: true,
        readOnly: widget.locked,
        semantics: semantics,
        onChanged: (String text) => setState(() => _draft = text),
        onSubmitted: (_) => _finish(left: false),
        onFocus: _focus,
        onKey: (KeyPress press) => onKey(press) || _key(press),
      ),
    );
    // The field keeps its place while somebody types a name that has a
    // picture, else it would lose the focus with it.
    return StyledBox(
      styles: const <BoxStyle>[_line],
      children: <Widget>[
        if (picture != null)
          SpriteView(picture, size: 20, key: const ValueKey<String>('picture')),
        field,
        if (widget.adds && !widget.locked)
          AddName(
            key: const ValueKey<String>('add'),
            onPressed: _query.trim().isEmpty
                ? null
                : () => _finish(left: false),
          ),
      ],
    );
  }
}

/// The plus behind a field for one more name.
class AddName extends StatelessWidget {
  const AddName({required this.onPressed, super.key});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    icon: ArcaneIcon.plus(size: IconSize.sm),
    size: ButtonSize.iconSm,
    tooltip: huiText('Add'),
    disabled: onPressed == null,
    onPressed: onPressed,
  );
}

/// How many entries a list of suggestions has, for a screen reader.
String matchCount(int count) => huiPlural(
  'suggest.matches',
  count,
  oneEnglish: '{count} match',
  otherEnglish: '{count} matches',
);

import 'dart:async';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../commands/key_table.dart';
import '../doctype/unread_reason.dart';
import '../frame/kit_words.dart';
import '../frame/places.dart';
import '../l10n/hui_localizations.dart';
import '../logic/json_schema.dart';
import '../property/document_editor.dart' show PlacedIssue;
import '../property/json_path.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/editor_ui.dart';
import '../session/open_workspace.dart';
import '../session/watch.dart';
import '../state/editor_store.dart';
import '../state/notifier.dart';
import '../value/name_field.dart' show matchCount;
import 'code_bar.dart';
import 'code_card.dart';
import 'code_completion.dart';
import 'code_drafts.dart';
import 'code_hover.dart';
import 'code_model.dart';
import 'code_reading.dart';
import 'code_suggest.dart';
import 'code_text.dart';
import 'json_places.dart';

/// The file of the open document as text. What is typed changes the document
/// when it is applied.
class CodeView extends StatelessWidget {
  const CodeView({super.key});

  @override
  Widget build(BuildContext context) => WatchOpen<_Seen>(
    also: (EditorSession session, OpenWorkspace open) => <Listenable>[
      open.problems,
    ],
    pick: (EditorSession session, OpenWorkspace open) => (
      id: open.workspace.activeId,
      revision: open.store.documentRevision,
      drafts: open.drafts.revision,
      problems: open.document.problems,
      refused: open.store.codeError,
      wrong: open.problems.refusedIn(open.workspace.activeId ?? ''),
      reveal: session.ui.reveal,
      locked: open.locked,
      advanced: session.advanced,
    ),
    builder: (BuildContext context, OpenWorkspace open, _Seen seen) =>
        seen.id == null
        ? const SizedBox.shrink()
        : _Code(
            key: ValueKey<String>(seen.id!),
            session: EditorScope.of(context),
            open: open,
            id: seen.id!,
            seen: seen,
          ),
  );
}

/// What the text is drawn from.
typedef _Seen = ({
  String? id,
  int revision,
  int drafts,
  List<PlacedIssue> problems,
  String? refused,
  UnreadReason? wrong,
  Reveal? reveal,
  bool locked,
  bool advanced,
});

/// Where somebody was in the texts of a workspace.
final class _Memory {
  static final Expando<_Memory> _of = Expando<_Memory>();
  static _Memory of(OpenWorkspace open) => _of[open] ??= _Memory();

  final Map<String, int> carets = <String, int>{};

  /// The newest request to show a setting that was followed.
  int reveal = 0;
}

class _Code extends StatefulWidget {
  const _Code({
    required this.session,
    required this.open,
    required this.id,
    required this.seen,
    super.key,
  });

  final EditorSession session;
  final OpenWorkspace open;
  final String id;
  final _Seen seen;

  @override
  State<_Code> createState() => _CodeState();
}

class _CodeState extends State<_Code> {
  final CaretControl _control = CaretControl();
  final CodePlace _place = CodePlace();

  /// The text of the document as Code shows it, and the one it was made of.
  String _source = '', _clean = '';

  /// What stands in the field.
  String _text = '';
  late CodeReading _reading;

  /// Whether the text was here before Code was opened.
  bool _restored = false;
  bool _goesTo = false;

  CodeOffer _offer = CodeOffer.none;

  /// What a key means, and whether somebody asked for it or only rests on it.
  ({HuiCodeKeyDoc doc, bool asked})? _card;
  Timer? _reads, _rests;

  OpenWorkspace get _open => widget.open;
  EditorStore get _store => _open.store;
  CodeDraft? get _draft => _open.drafts.of(widget.id);
  GlossJsonObject? get _model => codeModel(_store);
  _Memory get _memory => _Memory.of(_open);

  @override
  void initState() {
    _takeDocument();
    _text = _draft?.text ?? _clean;
    _restored = _draft != null;
    _read();
    final Reveal? reveal = widget.seen.reveal;
    final int? caret = _memory.carets[widget.id];
    if (reveal != null && reveal.number > _memory.reveal) {
      _reveal(reveal, focuses: false);
    } else if (caret != null) {
      _goTo(caret.clamp(0, _text.length), focuses: false);
    } else if (widget.session.openPart case final part?) {
      _show(part.context.root, focuses: false);
    }
  }

  @override
  void didUpdateWidget(_Code oldWidget) {
    final _Seen seen = widget.seen, before = oldWidget.seen;
    if (seen.revision != before.revision) _takeDocument();
    final String next = _draft?.text ?? _clean;
    if (next != _text) {
      _replace(next);
    } else if (!identical(seen.problems, before.problems) ||
        seen.refused != null && before.refused == null) {
      _read();
    }
    final Reveal? reveal = seen.reveal;
    if (reveal != null && reveal.number > _memory.reveal) {
      // The keyboard of a phone would cover what is shown.
      final PageWindow window = PageWindow.of(context);
      window.afterBuild(() => _reveal(reveal, focuses: window.hovers));
    }
  }

  @override
  void dispose() {
    _reads?.cancel();
    _rests?.cancel();
    _place.dispose();
  }

  void _takeDocument() {
    final String source = _store.codeText;
    if (source == _source) return;
    _source = source;
    _clean = huiCodeViewText(source);
  }

  /// Another text came from outside: an undo, a change in Properties or on the
  /// server, a discarded draft.
  void _replace(String next) {
    final int? caret = _control.value?.caret;
    final String before = _text;
    _text = next;
    _restored = false;
    _dropHelp();
    _read();
    if (caret == null) return;
    // The field has the text only after this build.
    PageWindow.of(context).afterBuild(() {
      if (!mounted) return;
      _control.select(caretIn(before, caret, next), focuses: false);
    });
  }

  void _read() {
    _reads?.cancel();
    _reads = null;
    _reading = CodeReading(_text, <PlacedIssue>[
      for (final PlacedIssue placed in widget.seen.problems)
        (path: codePath(_store, placed.path), issue: placed.issue),
    ], applied: _clean);
  }

  void _dropHelp() {
    _rests?.cancel();
    _card = null;
    _offer = CodeOffer.none;
  }

  // --- places -----------------------------------------------------------------

  void _reveal(Reveal reveal, {required bool focuses}) {
    if (_memory.reveal == reveal.number) return;
    _memory.reveal = reveal.number;
    _show(reveal.path, focuses: focuses);
  }

  /// Puts the caret at the setting [path] of the document, or at the letter
  /// that keeps the text from being one.
  void _show(JsonPath path, {required bool focuses}) {
    final JsonPath inside = codePath(_store, path);
    final int? at = inside.isDocument
        ? _reading.fault
        : JsonPlaces(_text).near(inside)?.start;
    _goTo((at ?? 0).clamp(0, _text.length), focuses: focuses);
  }

  void _goTo(int offset, {bool focuses = true}) {
    _place.follow(CaretText(_text, caret: offset));
    final (int line, int column) = _place.place;
    _control.goTo(line, column: column, focuses: focuses);
  }

  void _openLine(bool open) {
    if (open == _goesTo) return;
    setState(() => _goesTo = open);
    if (open) widget.session.focus(CodeBar.lineField);
  }

  // --- typing -----------------------------------------------------------------

  void _onChanged(String text) {
    if (text == _text) return;
    final bool grows = text.length > _text.length;
    _restored = false;
    _text = text;
    _card = null;
    if (_control.value case final CaretText now when grows || _offer.isOpen) {
      _suggest(now);
    }
    _reads?.cancel();
    _reads = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(_read);
    });
    setState(() {});
    if (text == _clean) {
      _open.drafts.drop(widget.id);
    } else {
      _open.drafts.park(widget.id, text, base: _source);
    }
    _store.clearCodeError();
  }

  /// After typing this comes within the build that shows the letters, so what
  /// typing changes is done in [_onChanged].
  void _onCaret(CaretText now, BoxArea? _) {
    _memory.carets[widget.id] = now.caret;
    _place.follow(now);
    if (_offer.isFor(now) && _card == null) return;
    setState(() {
      if (!_offer.isFor(now)) _offer = CodeOffer.none;
      _card = null;
    });
  }

  void _suggest(CaretText now, {bool asked = false}) {
    final GlossJsonObject? model = _model;
    final CodeOffer next = model == null || widget.seen.locked
        ? CodeOffer.none
        : CodeOffer.at(model, now, asked: asked);
    if (!next.isOpen && !_offer.isOpen) return;
    setState(() => _offer = next);
  }

  void _take(HuiCompletion item) {
    final CaretText next = _offer.taken(item);
    _control.edit(next);
    _suggest(next);
  }

  void _format() {
    _read();
    final String? next = _reading.formatted;
    if (next == null || next == _text) {
      setState(() {});
      return;
    }
    final int caret = _control.value?.caret ?? 0;
    _control.edit(CaretText(next, caret: caretIn(_text, caret, next)));
  }

  // --- what a key means -------------------------------------------------------

  void _onPoint(int? offset, BoxArea? _) {
    _rests?.cancel();
    if (_card case (doc: final HuiCodeKeyDoc doc, asked: false)
        when _keyAt(offset)?.start != doc.start) {
      setState(() => _card = null);
    }
    if (offset == null || _card != null) return;
    _rests = Timer(const Duration(milliseconds: 400), () {
      if (!mounted || _offer.isOpen) return;
      final HuiCodeKeyDoc? doc = _keyAt(offset);
      if (doc != null) setState(() => _card = (doc: doc, asked: false));
    });
  }

  HuiCodeKeyDoc? _keyAt(int? offset) {
    final GlossJsonObject? model = _model;
    return model == null || offset == null
        ? null
        : huiCodeKeyDoc(root: model, source: _text, offset: offset);
  }

  /// Says what the key at the caret means, and hides it again.
  void _explain() {
    _rests?.cancel();
    final HuiCodeKeyDoc? doc = _card == null
        ? _keyAt(JsonPlaces(_text).keyFor(_control.value?.caret ?? 0, _text))
        : null;
    setState(() {
      _offer = CodeOffer.none;
      _card = doc == null ? null : (doc: doc, asked: true);
    });
    if (doc != null) _control.reveal(doc.start);
  }

  bool _onKey(KeyPress press) {
    if (KeyTable.of('code-key').key.matches(press)) {
      _explain();
      return true;
    }
    if (KeyTable.of('code-line').key.matches(press)) {
      _openLine(true);
      return true;
    }
    if (press.key == BoxKey.escape && _card != null && !_offer.isOpen) {
      setState(() => _card = null);
      return true;
    }
    return false;
  }

  // --- what is drawn ------------------------------------------------------------

  /// That there is text to apply stands in the footer of the page.
  CodeState? _state() {
    final String? refused = widget.seen.refused;
    if (_reading.isEmpty) {
      return refused != null
          ? null
          : CodeState(huiText('Empty'), WorkTone.problem);
    }
    if (_reading.fault != null) {
      return refused != null
          ? null
          : CodeState(_fault(), WorkTone.problem, onTap: _goToFault);
    }
    if (_draft == null) return null;
    if (widget.seen.wrong case final UnreadReason wrong when refused == null) {
      return CodeState(
        wrong.message,
        WorkTone.problem,
        onTap: () =>
            _show(JsonPath.ofIssue(wrong.path, _reading.json), focuses: true),
      );
    }
    if (_open.drafts.isStale(widget.id, _source)) {
      return CodeState(
        huiText('The document changed elsewhere'),
        WorkTone.warning,
      );
    }
    return _restored
        ? CodeState(
            huiText('Restored text that was not applied'),
            WorkTone.warning,
          )
        : null;
  }

  void _goToFault() {
    if (_reading.fault case final int fault) {
      _goTo(fault.clamp(0, _text.length));
    }
  }

  String _fault() => huiText('Not valid JSON at line {line}', <String, Object?>{
    'line': _reading.faultLine,
  });

  static const BoxStyle _column = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    grow: 1,
    minWidth: Length.zero,
    minHeight: Length.zero,
  );

  @override
  Widget build(BuildContext context) {
    final bool locked = widget.seen.locked;
    final String? refused = widget.seen.refused;
    return StyledBox(
      styles: const <BoxStyle>[_column],
      children: <Widget>[
        WorkSuggest<HuiCompletion>(
          label: huiText('Suggestions'),
          matches: _offer.matches,
          word: _offer.word,
          emptyLabel: locked ? null : huiText('Nothing matches'),
          onAsked: () {
            if (_control.value case final CaretText now) {
              _suggest(now, asked: true);
            }
          },
          at: () => _control.area,
          countLabel: matchCount,
          onChosen: _take,
          builder: (KeyHandler onKey, BoxSemantics semantics) => WorkCode(
            id: Places.code,
            label: huiText('Code'),
            text: _text,
            control: _control,
            coloring: jsonColoring,
            problems: _reading.problems,
            checked: _reading.text,
            readOnly: locked,
            words: KitWords.code,
            semantics: semantics,
            onChanged: _onChanged,
            onCaret: _onCaret,
            onPoint: _onPoint,
            onKey: (KeyPress press) => _onKey(press) || onKey(press),
          ),
        ),
        if (_card case (doc: final HuiCodeKeyDoc doc, asked: _))
          CodeCard(
            doc: doc,
            area: () => _control.areaAt(doc.start),
            advanced: widget.seen.advanced,
          ),
        StyledBox(
          semantics: const BoxSemantics(role: BoxRole.status),
          styles: const <BoxStyle>[BoxStyle.spokenOnly],
          children: <Widget>[
            if (_card case (doc: final HuiCodeKeyDoc doc, asked: true))
              TextRun('${doc.title}. ${doc.body}'),
          ],
        ),
        WorkNotices(<WorkNotice>[
          if (refused != null)
            WorkNotice(
              id: 'refused',
              tone: WorkTone.problem,
              text: huiText('Cannot be applied: {reason}', <String, Object?>{
                'reason': _reading.fault == null ? refused : _fault(),
              }),
              onDismiss: _store.clearCodeError,
            ),
        ], dismiss: huiText('Dismiss')),
        CodeBar(
          state: _state(),
          place: _place,
          lines: '\n'.allMatches(_text).length + 1,
          goesTo: _goesTo,
          onGo: _openLine,
          onBack: _control.focus,
          onLine: _control.goTo,
          onExplain: _explain,
          onFormat:
              locked ||
                  _reading.formatted == null ||
                  _reading.formatted == _text
              ? null
              : _format,
        ),
      ],
    );
  }
}

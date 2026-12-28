import '../../l10n/hui_localizations.dart';
import '../../logic/motd_preview.dart';
import '../../model/gloss_motd.dart';
import '../../property/specs.dart';
import '../../session/editor_session.dart';
import '../../state/editor_store.dart' show StoreOpenDocument;
import '../../state/notifier.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import 'motd_links.dart' show linkName;

/// Where a player meets the document.
enum MotdScreen { list, pause, links }

/// The one ping that the stage shows. A client asks once and keeps the answer,
/// so nothing moves until somebody asks again.
final class MotdPing extends ChangeNotifier {
  MotdPing._();

  static final Expando<MotdPing> _all = Expando<MotdPing>();

  static MotdPing of(EditorSession session) => _all[session] ??= MotdPing._();

  /// When it was asked for.
  int ms = DateTime.now().millisecondsSinceEpoch;

  /// Counts the pings, for a rotation in order and for one by chance.
  int number = 0;

  String? _document, _entry;
  PartRef? _part;

  MotdScreen get screen => _screen;
  MotdScreen _screen = MotdScreen.list;
  set screen(MotdScreen value) {
    if (value == _screen) return;
    _screen = value;
    scrolled = 0;
    notifyListeners();
  }

  /// How far the links are scrolled.
  int scrolled = 0;
  void scroll(int way, int most) {
    final int next = (scrolled + way).clamp(0, most);
    if (next == scrolled) return;
    scrolled = next;
    notifyListeners();
  }

  /// Whether the players show without a pointer.
  bool get told => _told;
  bool _told = false;
  void tell() {
    _told = !_told;
    notifyListeners();
  }

  /// The time of the stage at which the ping went out, or null when nobody
  /// watched it go.
  int? sent;

  /// The key of the entry that was opened last.
  String? get entry => _entry;

  void refresh(int now) {
    _ask();
    sent = now;
    notifyListeners();
  }

  /// Another entry is another answer, so it is asked for again.
  void show(String document, String? entry) {
    if (document != _document) {
      _document = document;
      _entry = entry;
      _ask();
    } else if (entry != null && entry != _entry) {
      _entry = entry;
      _ask();
    }
  }

  /// Links are looked at where a player finds them.
  void open(PartRef part) {
    if (part == _part) return;
    _part = part;
    _screen = part.group == 'links' ? MotdScreen.links : MotdScreen.list;
  }

  void _ask() {
    sent = null;
    _told = false;
    ms = DateTime.now().millisecondsSinceEpoch;
    number++;
  }
}

/// A request that a person describes in the sample, and what it is answered
/// with. Only Advanced has it.
abstract final class MotdRequest {
  // Names of programs, in every language the same.
  static const String _paper = 'Paper';
  static const String _spigot = 'Spigot';
  static const String _velocity = 'Velocity';

  /// The protocol of 26.4.1, whose client the stage draws.
  static const int _game = 779;

  static const SampleSwitch _simulate = SampleSwitch(
    'simulate',
    Words('Simulate request selection'),
    advanced: true,
  );
  static const SampleChoice _platform = SampleChoice(
    'platform',
    Words('Server platform'),
    'paper',
    <(String, Words)>[
      ('paper', Words(_paper)),
      ('spigot', Words(_spigot)),
      ('velocity', Words(_velocity)),
    ],
    advanced: true,
    within: _simulate,
  );
  static const SampleText _hostname = SampleText(
    'hostname',
    Words('Requested hostname'),
    'play.example.org',
    advanced: true,
    within: _simulate,
  );
  static const SampleText _protocol = SampleText(
    'protocol',
    Words('Client protocol number'),
    '$_game',
    placeholder: Words('Unknown'),
    check: _isProtocol,
    advanced: true,
    within: _simulate,
  );
  static const SampleText _time = SampleText(
    'time',
    Words('Request instant'),
    '',
    placeholder: Words('Now'),
    check: _isTime,
    advanced: true,
    within: _simulate,
  );
  static const SampleText _state = SampleText(
    'state',
    Words('Simulated server state'),
    '',
    placeholder: Words('As in the document'),
    advanced: true,
    within: _simulate,
  );
  static const SampleSwitch _enabled = SampleSwitch(
    'enabled',
    Words('MOTD feature enabled'),
    fallback: true,
    advanced: true,
    within: _simulate,
  );

  static const List<SampleRow> rows = <SampleRow>[
    _simulate,
    _platform,
    _hostname,
    _protocol,
    _time,
    _state,
    _enabled,
    SampleFact(
      'entry',
      Words('Entry'),
      _entryFact,
      advanced: true,
      within: _simulate,
    ),
    SampleFact(
      'icon',
      Words('Server icon'),
      _iconFact,
      advanced: true,
      within: _simulate,
    ),
    SampleFact(
      'links',
      Words('Server links'),
      _linksFact,
      advanced: true,
      within: _simulate,
    ),
  ];

  static T _of<T extends Object?>(EditorSession session, SampleRow row) =>
      session.sample.extra<T>(WorkspaceDocKind.motd, row);

  static bool isOn(EditorSession session) =>
      session.advanced && _of<bool>(session, _simulate);

  /// Whether the server speaks another version than the one who asks.
  static bool isOther(EditorSession session) =>
      isOn(session) &&
      (int.tryParse(_of<String>(session, _protocol)) ?? _game) != _game;

  static MotdPreviewPlatform platformOf(EditorSession session) => isOn(session)
      ? MotdPreviewPlatform.values.byName(_of<String>(session, _platform))
      : MotdPreviewPlatform.paper;

  /// The time of the ping: the one that was written down, else its own.
  static int timeOf(EditorSession session) {
    final String time = isOn(session) ? _of<String>(session, _time) : '';
    return DateTime.tryParse(time)?.millisecondsSinceEpoch ??
        MotdPing.of(session).ms;
  }

  /// Null when the clock settings of the document cannot be read.
  static MotdPreviewResult? answer(GlossMotdDoc doc, EditorSession session) {
    final String state = _of<String>(session, _state);
    final int number = MotdPing.of(session).number;
    try {
      return simulateMotdRequest(
        doc,
        MotdPreviewRequest(
          epochMillis: timeOf(session),
          hostname: _of<String>(session, _hostname),
          protocol: int.tryParse(_of<String>(session, _protocol)),
          online: session.sample.online,
          maximum: session.sample.maxOnline,
          state: state.isEmpty ? null : state,
          platform: platformOf(session),
          motdEnabled: _of<bool>(session, _enabled),
        ),
        sequence: number,
        randomSeed: number,
      );
    } on FormatException {
      return null;
    }
  }

  static String? _isProtocol(String text) {
    final int? number = int.tryParse(text);
    return text.isEmpty || number != null && number >= 0 && number <= 2147483647
        ? null
        : huiText('Enter a whole number');
  }

  static final RegExp _zone = RegExp(r'(Z|[+-]\d{2}:?\d{2})$');

  static String? _isTime(String text) =>
      text.isEmpty || _zone.hasMatch(text) && DateTime.tryParse(text) != null
      ? null
      : huiText('Use a time such as 2026-01-31T18:00:00Z.');

  static MotdPreviewResult? _answerOf(EditorSession session) {
    final GlossMotdDoc? doc = session.open?.store.motdDoc;
    return doc == null ? null : answer(doc, session);
  }

  static String _entryFact(EditorSession session) {
    final MotdPreviewResult? answer = _answerOf(session);
    return answer == null
        ? cannotAnswer
        : answer.selectedIndex == null
        ? huiText('No eligible response; the original ping is retained.')
        : huiText(
            'Selected entry {index}; eligible responses: {count}.',
            <String, Object?>{
              'index': answer.selectedIndex! + 1,
              'count': answer.eligible.length,
            },
          );
  }

  static String _iconFact(EditorSession session) =>
      _answerOf(session)?.icon ?? huiText('Original server icon');

  static String _linksFact(EditorSession session) {
    final List<GlossMotdLink> links =
        _answerOf(session)?.links ?? const <GlossMotdLink>[];
    return links.isEmpty
        ? huiText('None')
        : <String>[
            for (final GlossMotdLink link in links)
              '${linkName(link.type ?? '', link.label ?? '')}: ${link.url}',
          ].join('\n');
  }

  static String get cannotAnswer => huiText(
    'The request cannot be simulated. Check the UTC instant, nonnegative counts, protocol number, and document clock settings.',
  );
}

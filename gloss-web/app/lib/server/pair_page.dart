import 'dart:async';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../frame/kit_words.dart';
import '../l10n/hui_localizations.dart';
import '../services/server/pairing.dart';
import '../services/server/scope_words.dart';
import '../services/server/server_connection.dart';
import '../services/server/server_hub.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../state/workspace_route.dart';
import 'pair_block.dart';
import 'pair_copy.dart';
import 'server_parts.dart';

/// Shows which server a pairing link belongs to and what it allows, then
/// pairs. Without a link that works it asks for one. The code stays in
/// memory; the address is only `#/pair` by then, so that the secret is in no
/// history.
class PairPage extends StatefulWidget {
  const PairPage({this.code, this.serverId, super.key});

  /// The code of a pairing link, or empty.
  final String? code;

  /// The server to pair again.
  final String? serverId;

  static const String pairId = 'pair-submit';
  static const String nameId = 'pair-browser-name';

  /// What the server takes as the name of a client.
  static const int nameLimit = 128;

  @override
  State<PairPage> createState() => _PairPageState();
}

class _PairPageState extends State<PairPage> {
  EditorSession? _session;
  String _code = '';
  PairingPayload? _payload;
  PairProblem? _problem;

  /// On by default: the server can revoke the pairing and it ends when nobody
  /// uses it; one for this tab only would make every new tab ask again.
  bool _remembers = true;
  bool _isBusy = false;
  bool _showsDetails = false;
  String _name = '';

  /// Runs while the server makes this browser wait; Pair stays off until then.
  Timer? _wait;

  @override
  void didChangeDependencies() {
    if (_session != null) return;
    _session = EditorScope.of(context);
    _name = browserName(_session!.host.page.userAgent);
    _read(widget.code ?? '');
    _focusFirst();
  }

  @override
  void didUpdateWidget(PairPage oldWidget) {
    if (oldWidget.code == widget.code || (widget.code ?? '').isEmpty) return;
    _read(widget.code!);
    _focusFirst();
  }

  @override
  void dispose() => _wait?.cancel();

  void _focusFirst() => PageWindow.of(context).afterBuild(() {
    if (!mounted) return;
    _session!.focus(_needsLink ? PairBlock.linkId : PairPage.pairId);
  });

  bool get _needsLink => _payload == null || (_problem?.newLink ?? false);

  PairProblem _problemOf(String code) => pairProblemOf(
    code,
    pageOrigin: _session!.host.page.origin,
    directUrl: _payload?.directUrl,
  );

  /// Shows [problem]. One with a wait keeps Pair off, counts down and goes.
  void _refuse(PairProblem problem) {
    _wait?.cancel();
    _wait = null;
    _problem = problem;
    final Duration? wait = problem.wait;
    if (wait == null) return;
    final DateTime ends = DateTime.now().add(wait);
    _wait = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      final Duration left = ends.difference(DateTime.now());
      setState(() {
        // A newer problem stays; only the line of the wait counts.
        final bool counts = _problem?.wait != null;
        if (left > Duration.zero) {
          if (counts) _problem = pairingLimit(left);
          return;
        }
        timer.cancel();
        _wait = null;
        if (counts) _problem = null;
      });
    });
  }

  /// Reads [code]. Whether it still works, the server says: the clock here
  /// may be wrong.
  void _read(String code) {
    _code = code;
    _payload = null;
    _problem = null;
    if (code.isEmpty) return;
    try {
      final PairingPayload payload = decodePairingCode(code);
      _payload = payload;
      unawaited(_checkPaths(code, payload));
    } on PairingCodeError {
      _problem = notALink;
    }
  }

  /// Says before Pair is pressed when the server refuses the address of this
  /// page and the link has no relay that answers.
  Future<void> _checkPaths(String code, PairingPayload payload) async {
    if (payload.directUrl == null) return;
    final ServerHub hub = _session!.servers;
    final List<bool> found = await Future.wait<bool>(<Future<bool>>[
      hub.relayAnswers(code),
      hub.directRefusesOrigin(code),
    ]);
    if (!mounted || _code != code || _problem != null) return;
    // A link without a relay counts as answered, but has nothing else.
    final bool relayCarries = payload.relayUrl != null && found[0];
    if (!found[1] || relayCarries) return;
    setState(() => _refuse(_problemOf('origin-not-allowed')));
  }

  Future<void> _pair() async {
    if (_payload == null || _isBusy || _wait != null) return;
    final EditorSession session = _session!;
    setState(() {
      _isBusy = true;
      _problem = null;
    });
    PairProblem problem;
    try {
      final String name = _name.trim();
      final String id = await session.servers.pair(
        _code,
        remember: _remembers,
        client: name.isEmpty ? null : name,
      );
      if (session.servers.storageRefused) {
        session.messages.warn(
          huiText(
            'Paired with {server} for this tab only. The browser refused storage.',
            <String, Object?>{'server': session.servers.server(id)?.name ?? id},
          ),
        );
      }
      session.leavePair(serverWorkspaceHash(id));
      return;
    } on PairingRefused catch (refused) {
      problem = pairProblemFor(
        refused,
        pageOrigin: session.host.page.origin,
        directUrl: _payload?.directUrl,
      );
    } on PairingCodeError {
      problem = notALink;
    } on Object {
      problem = _problemOf('dropped');
    }
    if (!mounted) return;
    setState(() {
      _isBusy = false;
      _refuse(problem);
    });
    _focusFirst();
  }

  /// Back to the workspace whose server was to be paired again, or to Start.
  void _leave() {
    final EditorSession session = _session!;
    final String? open = session.open?.serverId;
    open != null && open == widget.serverId
        ? session.leavePair(serverWorkspaceHash(open))
        : session.leavePair();
  }

  void _useLink(String code) {
    setState(() => _read(code));
    _focusFirst();
  }

  static const BoxStyle _page = BoxStyle(
    width: Length.percent(100),
    maxWidth: Length.px(520),
    margin: Insets.only(left: Length.auto, right: Length.auto),
    padding: Insets.only(
      left: Length.px(12),
      right: Length.px(12),
      top: Length.px(48),
      bottom: Length.px(24),
    ),
    on: <BoxOn>[
      BoxOn(BoxWhen.atMost(760), BoxStyle(padding: Insets.all(Length.px(12)))),
    ],
  );

  /// In line with the facts under it.
  static const BoxStyle _title = BoxStyle(
    padding: Insets.symmetric(horizontal: Length.px(4)),
  );
  static const BoxStyle _end = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    rowGap: Length.px(12),
    padding: Insets.symmetric(
      horizontal: Length.px(12),
      vertical: Length.px(8),
    ),
    minWidth: Length.zero,
  );
  static const BoxStyle _buttons = BoxStyle(
    display: BoxDisplay.flex,
    justify: BoxAlign.end,
    columnGap: Length.px(8),
  );

  /// The server a link names, or the one that is paired again.
  String? get _serverName {
    final PairingPayload? payload = _payload;
    final String? id = payload?.serverId ?? widget.serverId;
    return payload?.serverName ??
        (id == null ? null : _session!.servers.server(id)?.name) ??
        payload?.label;
  }

  /// Asks for as much as the pairing before, or as the link that failed.
  String get _command {
    final PairingPayload? payload = _payload;
    final String? id = payload?.serverId ?? widget.serverId;
    if (id != null && _session!.servers.server(id) != null) {
      return _session!.servers.pairAgainCommand(id);
    }
    return payload == null
        ? pairCommand()
        : pairCommand(scopes: payload.scopes, folders: payload.folders);
  }

  @override
  Widget build(BuildContext context) {
    final String? server = _serverName;
    final String title = server == null
        ? huiText('Pair a server')
        : huiText('Pair {server}', <String, Object?>{'server': server});
    return WorkScroll(
      padding: 0,
      child: StyledBox(
        styles: const <BoxStyle>[_page],
        children: <Widget>[
          WorkIsland(
            label: title,
            children: <Widget>[
              StyledBox(
                styles: const <BoxStyle>[_title],
                children: <Widget>[WorkHeading(title, tag: BoxTag.h1)],
              ),
              if (!_needsLink) _facts(_payload!),
              StyledBox(
                styles: const <BoxStyle>[_end],
                children: <Widget>[
                  if (_problem case final PairProblem problem)
                    _Refusal(problem),
                  if (_needsLink)
                    PairBlock(
                      key: ValueKey<String>('link-$_code'),
                      command: _command,
                      autofocus: true,
                      onCode: _useLink,
                    ),
                  StyledBox(
                    styles: const <BoxStyle>[_buttons],
                    children: <Widget>[
                      Button.outline(
                        label: huiText('Cancel'),
                        size: ButtonSize.sm,
                        onPressed: _leave,
                      ),
                      if (!_needsLink)
                        Button(
                          id: PairPage.pairId,
                          label: huiText('Pair'),
                          size: ButtonSize.sm,
                          loading: _isBusy,
                          loadingLabel: huiText('Pair'),
                          disabled: _wait != null,
                          onPressed: _pair,
                        ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _facts(PairingPayload payload) => WorkProperties(
    children: <Widget>[
      WorkProperty(
        label: huiText('Link'),
        control: StyledBox.text(
          huiText('Works until {time}, once', <String, Object?>{
            'time': clockTime(payload.expiresAt),
          }),
        ),
      ),
      WorkProperty(
        label: huiText('Allows'),
        tip: huiText(
          'What this link allows. Run /gloss editor pair with scopes= or folders= for less.',
        ),
        control: TextLines(scopeLines(payload.scopes)),
      ),
      if (payload.folders case final List<String> folders)
        WorkProperty(label: huiText('Folders'), control: TextLines(folders)),
      WorkProperty(
        label: huiText('Remember this browser'),
        tip: huiText(
          'Off on a shared computer: the pairing then ends with this tab.',
        ),
        control: ToggleSwitch(
          label: '',
          ariaLabel: huiText('Remember this browser'),
          states: KitWords.onOff,
          value: _remembers,
          onChanged: _isBusy
              ? null
              : (bool value) => setState(() => _remembers = value),
        ),
      ),
      WorkGroup(
        label: huiText('Details'),
        open: _showsDetails,
        onToggle: (bool open) => setState(() => _showsDetails = open),
        builder: () => WorkProperties(
          children: <Widget>[
            copyRow(
              huiText('Fingerprint'),
              payload.fingerprint,
              tip: huiText('Must match what /gloss editor status prints.'),
            ),
            if (payload.directUrl case final String direct)
              copyRow(huiText('Direct'), direct),
            if (payload.relayUrl case final String relay)
              copyRow(huiText('Relay'), relay),
            WorkProperty(
              label: huiText('Browser name'),
              controlId: PairPage.nameId,
              tip: huiText(
                'The name /gloss editor tokens shows for this browser.',
              ),
              control: WorkText(
                id: PairPage.nameId,
                label: huiText('Browser name'),
                value: _name,
                readOnly: _isBusy,
                onChanged: (String text) => setState(
                  () => _name = text.length > PairPage.nameLimit
                      ? text.substring(0, PairPage.nameLimit)
                      : text,
                ),
                onSubmitted: (String _) => unawaited(_pair()),
              ),
            ),
            if (payload.label case final String label)
              copyRow(
                huiText('Link name'),
                label,
                tip: huiText('The label= the link was made with.'),
              ),
          ],
        ),
      ),
    ],
  );
}

/// What happened and what to do next.
class _Refusal extends StatelessWidget {
  const _Refusal(this.problem);

  final PairProblem problem;

  @override
  Widget build(BuildContext context) => StyledBox(
    semantics: const BoxSemantics(role: BoxRole.alert),
    children: <Widget>[
      StyledBox.text(
        problem.title,
        tag: BoxTag.p,
        styles: <BoxStyle>[
          BoxStyle(
            color: WorkColors.of(context).inkOf(WorkTone.problem),
            weight: 600,
          ),
        ],
      ),
      if (problem.next.isNotEmpty) StyledBox.text(problem.next, tag: BoxTag.p),
    ],
  );
}

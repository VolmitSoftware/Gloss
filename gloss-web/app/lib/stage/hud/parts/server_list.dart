import '../../../l10n/hui_localizations.dart';
import '../hud_mark.dart';
import '../hud_text.dart';
import 'controls.dart';
import 'tab_list.dart';
import 'tooltip.dart';
import 'window.dart';

/// What a server has answered to a ping.
final class HudServer {
  const HudServer(
    this.name, {
    required this.text,
    required this.count,
    this.icon,
    this.ping = 0,
    this.sample = const <HudLine>[],
    this.version,
  });

  final HudLine name;

  /// Both lines in one text, for the client wraps them together.
  final HudLine text;

  /// `12/100`, or `???`.
  final String count;

  /// The address of a picture with 64 pixels.
  final String? icon;
  final int ping;

  /// Shows under the pointer on [count].
  final List<HudLine> sample;

  /// Stands in red for the count when the client is of another version.
  final HudLine? version;
}

/// `JoinMultiplayerScreen` with one server between others. A press on the row
/// is one on [server], on its count one on [count] and on the arrow [join].
final class HudServerList implements HudWindow {
  const HudServerList(this.answer, {this.told = false, this.asks = false});

  final HudServer answer;

  /// The ping is on its way, and nothing of an answer is there.
  final bool asks;

  /// Whether the players show without a pointer, for a finger.
  final bool told;

  static const Object server = 'server',
      count = 'server-count',
      join = 'server-join';

  static const int header = 33, footer = 60, row = 36;

  @override
  bool get fillsScreen => true;
  @override
  bool get blurs => true;

  int leftOn(HudSheet sheet) => sheet.middle - 150;

  @override
  void lay(HudSheet sheet) {
    final int bottom = sheet.height - footer;
    sheet
      ..fill(0, 0, sheet.width, sheet.height, 0x40000000)
      ..fill(0, header, sheet.width, bottom - header, 0x70000000);
    _title(sheet);
    ({List<HudLine> lines, int x, int y})? tip;
    sheet.crop(0, header, sheet.width, bottom - header, () {
      tip = _row(sheet, 0, answer, quiet: false);
      for (int at = 1; at <= 2; at++) {
        _row(sheet, at, _other, quiet: true);
      }
    });
    sheet
      ..image('header_separator', 0, header - 2, width: sheet.width, height: 2)
      ..image('footer_separator', 0, bottom, width: sheet.width, height: 2);
    _buttons(sheet);
    if (tip case (:final List<HudLine> lines, :final int x, :final int y)) {
      layTooltip(sheet, lines, x, y);
    }
  }

  static void _title(HudSheet sheet) => sheet.centered(
    HudLine.plain(huiText('Play Multiplayer')),
    sheet.middle,
    bandMiddle(0, header, 9),
  );

  /// Another server of the player, which only shows what a row looks like.
  static final HudServer _other = HudServer(
    HudLine.plain(huiText('Other server'), color: 0x808080),
    // The answer of a server that nobody has set up.
    text: HudLine.plain('A Minecraft Server', color: 0x555555),
    count: '0/20',
  );

  ({List<HudLine> lines, int x, int y})? _row(
    HudSheet sheet,
    int at,
    HudServer server, {
    required bool quiet,
  }) {
    final int x = leftOn(sheet), y = header + 4 + at * row;
    final double alpha = quiet ? .4 : 1;
    sheet.words(server.name, x + 35, y + 1);
    final bool waits = asks && !quiet;
    if (!waits) {
      for (final (int i, HudLine line)
          in sheet.font.wrap(server.text, 267).take(2).indexed) {
        sheet.words(line, x + 35, y + 12 + 9 * i);
      }
    }
    if (server.icon case final String icon) {
      sheet.picture(icon, x, y, 32, 32);
    } else {
      sheet.image('unknown_server', x, y, width: 32, height: 32, alpha: alpha);
    }
    final bool other = server.version != null;
    final int bars = x + 286;
    sheet.image(
      waits
          ? _asking(sheet.tick)
          : other
          ? 'server_list/incompatible'
          : _bars(server.ping),
      bars,
      y,
      alpha: alpha,
    );
    final HudLine count = waits
        ? HudLine.empty
        : server.version ?? _count(server.count, quiet);
    final int width = sheet.font.width(count);
    final int left = bars - width - 5;
    sheet.words(count, left, y + 1);
    if (quiet) return null;

    if (sheet.hovers(x - 2, y - 2, 305, row)) _arrows(sheet, x, y);
    sheet
      ..spot(
        HudServerList.server,
        x - 2,
        y - 2,
        305,
        row,
        label: server.name.plain,
      )
      ..spot(join, x + 16, y, 16, 32, label: huiText('Join Server'));
    if (waits) return null;
    sheet.spot(
      HudServerList.count,
      left,
      y,
      width,
      9,
      label: server.sample.isEmpty
          ? null
          : '${count.plain}, ${huiText('Hover sample')}',
    );
    final ({double x, double y})? pointer = sheet.pointer;
    if (pointer != null && sheet.hovers(bars, y, 11, 9)) {
      return (
        lines: <HudLine>[
          HudLine.plain(
            other ? huiText('Incompatible version!') : '${server.ping} ms',
          ),
        ],
        x: pointer.x.toInt(),
        y: pointer.y.toInt(),
      );
    }
    final bool points = pointer != null && sheet.hovers(left, y, width + 1, 9);
    if (server.sample.isEmpty || !points && !told) return null;
    return (
      lines: server.sample,
      x: points ? pointer.x.toInt() : left + width ~/ 2,
      y: points ? pointer.y.toInt() : y + 4,
    );
  }

  static void _arrows(HudSheet sheet, int x, int y) {
    sheet.fill(x, y, 32, 32, 0xA0909090);
    void arrow(String name, {required bool hovered}) =>
        sheet.image('server_list/$name${hovered ? '_highlighted' : ''}', x, y);
    arrow('join', hovered: sheet.hovers(x + 16, y, 16, 32));
    arrow('move_down', hovered: sheet.hovers(x, y + 16, 16, 16));
  }

  static String _asking(int tick) {
    final int at = tick ~/ 2 % 8;
    return 'server_list/pinging_${at > 4 ? 9 - at : at + 1}';
  }

  static String _bars(int ping) => switch (HudTab.bars(ping)) {
    'unknown' => 'server_list/unreachable',
    final String bars => 'server_list/ping_$bars',
  };

  /// `ServerStatusPinger.formatPlayerCount`.
  static HudLine _count(String count, bool quiet) {
    final int slash = count.indexOf('/');
    final int color = quiet ? 0x555555 : 0xAAAAAA;
    return slash < 0
        ? HudLine.plain(count, color: 0x555555)
        : HudLine(<HudRun>[
            HudRun(count.substring(0, slash), color: color),
            const HudRun('/', color: 0x555555),
            HudRun(count.substring(slash + 1), color: color),
          ]);
  }

  static void _buttons(HudSheet sheet) {
    final int left = sheet.middle - 154;
    void row(int y, int width, List<(String, bool)> buttons) {
      for (final (int i, (String label, bool on)) in buttons.indexed) {
        layButton(
          sheet,
          HudLine.plain(label),
          left + i * (width + 4),
          y,
          width,
          enabled: on,
        );
      }
    }

    row(sheet.height - 52, 100, <(String, bool)>[
      (huiText('Join Server'), false),
      (huiText('Direct Connection'), true),
      (huiText('Add Server'), true),
    ]);
    row(sheet.height - 28, 74, <(String, bool)>[
      (huiText('Edit'), false),
      (huiText('Delete'), false),
      (huiText('Refresh'), true),
      (huiText('Back'), true),
    ]);
  }

  @override
  Iterable<String> get spoken => <String>[
    answer.name.plain,
    if (!asks) ...<String>[
      for (final HudLine line in answer.text.split) line.plain,
      answer.version?.plain ?? answer.count,
      for (final HudLine line in answer.sample) line.plain,
    ],
  ];
}

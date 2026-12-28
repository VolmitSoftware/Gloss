/// The two letter tables of the plugin.
library;

/// Ink of the letters 0 to 255 in `org.bukkit.map.MinecraftFont`, which the
/// plugin measures displays with; `-` is not in the font.
const String _mapInk =
    '-887777687887888777788787777788831455552444515155555555555114545'
    '65555555535555555555555555535355-5555545515425555555355555541465'
    '---------------------------------1-5------555-6-7885557757777755'
    '8888888888888888888888888588848876676777677688566666856765586561';

/// `forge/default-font-widths.json` from space to `~`, with the gap.
const String _advances =
    '4256666355562626666666666622565676666666646666666666666666646466'
    '3666665662653666666646666665257';
const Map<int, int> _blockAdvances = <int, int>{
  0x2588: 9,
  0x2591: 9,
  0x2592: 9,
  0x2593: 9,
  0x25a0: 8,
};

/// Pixels to the next letter as displays, boxes and particles count them.
int mapLetterAdvance(int unit, {bool bold = false}) =>
    (mapLetterInk(unit) ?? 5) + 1 + (bold ? 1 : 0);

int? mapLetterInk(int unit) => unit < _mapInk.length
    ? int.tryParse(_mapInk[unit])
    : unit == 0x191
    ? 5
    : null;

/// Pixels to the next letter as `px`, `pxPad` and the other pixel functions
/// count them.
int fontLetterAdvance(int rune) => rune >= 0x20 && rune <= 0x7e
    ? int.parse(_advances[rune - 0x20])
    : _blockAdvances[rune] ?? 6;

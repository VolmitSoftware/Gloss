/// The numbers of `config.yml` as Gloss starts with them. No document can
/// change them, so a picture always uses these.
abstract final class ConfigDefaults {
  static const int bossBars = 3;
  static const int markers = 12;
  static const int waypoints = 16;
  static const int particlesPerTick = 128;
  static const int particlePoints = 512;
  static const int damageNumbers = 2048;

  /// What `plugin.yml` lets every player do.
  static const Set<String> everyone = <String>{
    'gloss.language.self',
    'gloss.emoji.use',
    'gloss.bubbles.send',
    'gloss.indicators.show',
    'gloss.chat.msg',
    'gloss.chat.channel',
    'gloss.chat.mention',
    'gloss.chat.item',
    'gloss.waypoints.self',
    'gloss.behaviors.do',
  };
}

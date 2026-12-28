/// How much of a thing the server sends at a distance, by the defaults of its
/// `visibility` settings.
enum DistanceTier {
  full,
  reduced,
  minimal,
  culled;

  static DistanceTier of(double blocks) => blocks <= fullWithin
      ? full
      : blocks <= reducedWithin
      ? reduced
      : blocks <= culledBeyond
      ? minimal
      : culled;

  static const double fullWithin = 32;
  static const double reducedWithin = 64;
  static const double culledBeyond = 128;
}

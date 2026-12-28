import '../state/editor_store.dart' show HuiBackdropMode;

/// The colours drawn on a stage. They stand on the world or on a picture and
/// not on a pane, so the theme does not have them.
class StagePalette {
  const StagePalette({
    required this.dark,
    required this.background,
    required this.gridMinor,
    required this.gridMajor,
    required this.axis,
    required this.ground,
    required this.eyeLine,
    required this.label,
    required this.labelMuted,
    required this.labelBackground,
    required this.menuCenter,
    required this.anchor,
    required this.hitbox,
    required this.hitboxPassive,
    required this.selection,
    required this.selectionHalo,
    required this.overlap,
    required this.placeholder,
  });

  /// True on a dark ground.
  final bool dark;

  final String background;

  final String gridMinor;
  final String gridMajor;
  final String axis;
  final String ground;
  final String eyeLine;
  final String label;
  final String labelMuted;
  final String labelBackground;
  final String menuCenter;
  final String anchor;
  final String hitbox;
  final String hitboxPassive;
  final String selection;
  final String selectionHalo;
  final String overlap;
  final String placeholder;

  static const StagePalette _darkPalette = StagePalette(
    dark: true,
    background: '#0a0c0d',
    gridMinor: 'rgba(255, 255, 255, 0.055)',
    gridMajor: 'rgba(255, 255, 255, 0.13)',
    axis: 'rgba(255, 255, 255, 0.26)',
    ground: 'rgba(126, 214, 160, 0.62)',
    eyeLine: 'rgba(126, 214, 160, 0.34)',
    label: 'rgba(240, 244, 248, 0.92)',
    labelMuted: 'rgba(240, 244, 248, 0.55)',
    labelBackground: 'rgba(10, 12, 13, 0.78)',
    menuCenter: '#f2c94c',
    anchor: '#f2994a',
    hitbox: '#4aa3ff',
    hitboxPassive: 'rgba(74, 163, 255, 0.45)',
    selection: '#6ee7b7',
    selectionHalo: 'rgba(110, 231, 183, 0.22)',
    overlap: '#ff5a5a',
    placeholder: 'rgba(240, 244, 248, 0.35)',
  );

  /// Over a sky, which is bright by day and black at night.
  static const StagePalette _skyPalette = StagePalette(
    dark: true,
    background: '#0a0c0d',
    gridMinor: 'rgba(255, 255, 255, 0.14)',
    gridMajor: 'rgba(255, 255, 255, 0.34)',
    axis: 'rgba(255, 255, 255, 0.55)',
    ground: 'rgba(255, 255, 255, 0.75)',
    eyeLine: 'rgba(255, 255, 255, 0.6)',
    label: 'rgba(240, 244, 248, 0.96)',
    labelMuted: 'rgba(240, 244, 248, 0.8)',
    labelBackground: 'rgba(10, 12, 13, 0.78)',
    menuCenter: '#ffe08a',
    anchor: '#ffb066',
    hitbox: '#0b4fae',
    hitboxPassive: 'rgba(11, 79, 174, 0.5)',
    selection: '#ffffff',
    selectionHalo: 'rgba(8, 12, 16, 0.55)',
    overlap: '#d11f1f',
    placeholder: 'rgba(240, 244, 248, 0.35)',
  );

  static const StagePalette _lightPalette = StagePalette(
    dark: false,
    background: '#f4f5f3',
    gridMinor: 'rgba(12, 20, 18, 0.07)',
    gridMajor: 'rgba(12, 20, 18, 0.16)',
    axis: 'rgba(12, 20, 18, 0.32)',
    ground: 'rgba(24, 122, 74, 0.72)',
    eyeLine: 'rgba(24, 122, 74, 0.40)',
    label: 'rgba(14, 20, 18, 0.92)',
    labelMuted: 'rgba(14, 20, 18, 0.58)',
    labelBackground: 'rgba(250, 250, 249, 0.86)',
    menuCenter: '#b8860b',
    anchor: '#c26a12',
    hitbox: '#1f6fd0',
    hitboxPassive: 'rgba(31, 111, 208, 0.45)',
    selection: '#0f9d6c',
    selectionHalo: 'rgba(15, 157, 108, 0.20)',
    overlap: '#d43a3a',
    placeholder: 'rgba(14, 20, 18, 0.38)',
  );

  /// For a picture of the editor's own, on no backdrop.
  static StagePalette ofPage({required bool isLight}) =>
      isLight ? _lightPalette : _darkPalette;

  /// The squares have the colours of the page, the others their own.
  static StagePalette resolve(
    HuiBackdropMode mode, {
    required bool pageIsLight,
  }) => switch (mode) {
    HuiBackdropMode.sky => _skyPalette,
    HuiBackdropMode.dark => _darkPalette,
    HuiBackdropMode.checker => ofPage(isLight: pageIsLight),
  };
}

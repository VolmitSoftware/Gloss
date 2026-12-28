import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../l10n/hui_localizations.dart';
import '../property/json_path.dart';
import '../property/property_context.dart';
import '../property/specs.dart';
import '../services/image_library.dart';
import '../session/watch.dart';
import '../stage/playback.dart';
import '../stage/sprite_view.dart';
import '../state/notifier.dart';
import 'image_row.dart';
import 'inner_rows.dart';

/// The pictures of an animated icon, and how they play.
final class FramesRow extends RowSpec {
  const FramesRow(super.path, super.label);

  static const JsonPath _speed = JsonPath('speed');

  @override
  Object? watch(PropertyContext context) => <Object?>[
    context.value(path),
    context.value(_speed),
  ];

  @override
  Widget build(PropertyContext context) {
    final List<String> frames = switch (context.value(path)) {
      final List<Object?> list => list.whereType<String>().toList(),
      _ => const <String>[],
    };
    return WholeRow(
      context,
      this,
      Collection(
        children: <Widget>[
          NamelessRow(
            ImageRow(
              path,
              label,
              several: true,
              empty: const Words('No frames'),
            ),
            context,
          ),
          if (frames.length > 1)
            _Preview(
              context: context,
              frames: frames,
              speed: context.number(_speed, 2),
              onReverse: context.locked ? null : () => _reverse(context),
            ),
        ],
      ),
    );
  }

  void _reverse(PropertyContext context) {
    final Object? list = context.value(path);
    if (list is! List<Object?>) return;
    final String? problem = context.document.write(
      context.root.join(path),
      list.reversed.toList(),
      step: 'change frames',
    );
    if (problem != null) context.session.messages.problem(problem);
  }
}

/// The frames at the speed they have in the game.
class _Preview extends StatefulWidget {
  const _Preview({
    required this.context,
    required this.frames,
    required this.speed,
    required this.onReverse,
  });

  final PropertyContext context;
  final List<String> frames;
  final double speed;
  final VoidCallback? onReverse;

  @override
  State<_Preview> createState() => _PreviewState();
}

class _PreviewState extends State<_Preview> {
  late final Playback _playback = widget.context.session.playback;

  @override
  void initState() {
    super.initState();
    _playback.moves(this, true);
  }

  @override
  void dispose() {
    _playback.moves(this, false);
    super.dispose();
  }

  static const BoxStyle _line = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    wrap: true,
    columnGap: Length.px(8),
    rowGap: Length.px(4),
    padding: Insets.symmetric(horizontal: Length.px(8), vertical: Length.px(4)),
  );

  @override
  Widget build(BuildContext context) {
    final BoxStyle muted = BoxStyle(color: WorkColors.of(context).muted);
    return Watch<(int, bool)>(
      on: <Listenable>[_playback, _playback.everyTick],
      pick: () => (
        _playback.ticks ~/
            (widget.speed < 2 ? 2 : widget.speed) %
            widget.frames.length,
        _playback.playing,
      ),
      builder: (BuildContext context, (int, bool) now) {
        final (int frame, bool playing) = now;
        final StoredImage? image = widget.context.workspace.images.byPath(
          widget.frames[frame],
        );
        final String play = playing ? huiText('Pause') : huiText('Play');
        return StyledBox(
          styles: const <BoxStyle>[_line],
          children: <Widget>[
            if (image == null)
              ArcaneIcon.imageOff(size: IconSize.lg)
            else
              SpriteView(image.dataUri, size: 48),
            StyledBox.text(
              huiText('Frame {number} of {count}', <String, Object?>{
                'number': frame + 1,
                'count': widget.frames.length,
              }),
              styles: <BoxStyle>[const BoxStyle(tabularFigures: true), muted],
            ),
            IconButton(
              icon: (playing ? ArcaneIcon.pause : ArcaneIcon.play)(
                size: IconSize.sm,
              ),
              size: ButtonSize.iconSm,
              tooltip: play,
              semanticLabel: play,
              onPressed: _playback.toggle,
            ),
            if (widget.onReverse case final VoidCallback reverse)
              Button.ghost(
                label: huiText('Reverse frame order'),
                icon: ArcaneIcon.arrowUpDown(size: IconSize.sm),
                size: ButtonSize.sm,
                onPressed: reverse,
              ),
          ],
        );
      },
    );
  }
}

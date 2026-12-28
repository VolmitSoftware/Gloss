import 'package:arcane_ui/arcane_ui.dart';

import '../l10n/hui_localizations.dart';
import '../services/image_library.dart';
import '../session/editor_session.dart';
import '../session/open_workspace.dart';

/// Asks for pictures and keeps them in the workspace. Without [serverIcon]
/// they are fitted to what a text can show; a server icon keeps its 64 x 64
/// pixels, and any other size is refused.
Future<List<StoredImage>> uploadImages(
  EditorSession session,
  OpenWorkspace workspace, {
  bool several = false,
  bool serverIcon = false,
}) async {
  final Result<List<PageFile>>? picked = await session.files?.pick(
    accept: const <String>['image/*'],
    several: several,
  );
  if (picked == null || !picked.ok) return const <StoredImage>[];
  final List<PageFile> files = picked.value ?? const <PageFile>[];
  if (files.isEmpty) return const <StoredImage>[];
  final ImageLibrary images = workspace.images;
  final ImageAddOutcome outcome = serverIcon
      ? await images.addFaviconsFromFiles(files)
      : await images.addFromFiles(files);
  if (outcome.hasErrors) {
    session.messages.problem(outcome.errors.first, slot: 'images');
  } else if (outcome.hasWarnings) {
    session.messages.warn(outcome.warnings.first, slot: 'images');
  }
  return outcome.added;
}

/// The two buttons that bring a picture into a value: from the workspace, or
/// from the computer.
class ImageButtons extends StatefulWidget {
  const ImageButtons({
    required this.session,
    required this.workspace,
    required this.onImages,
    this.several = false,
    this.serverIcon = false,
    this.named = false,
    super.key,
  });

  final EditorSession session;
  final OpenWorkspace workspace;
  final ValueChanged<List<StoredImage>> onImages;
  final bool several, serverIcon;

  /// With words on the buttons, for a list; beside a field icons are enough.
  final bool named;

  @override
  State<ImageButtons> createState() => _ImageButtonsState();
}

class _ImageButtonsState extends State<ImageButtons> {
  bool _busy = false;

  Future<void> _upload() async {
    setState(() => _busy = true);
    try {
      final List<StoredImage> added = await uploadImages(
        widget.session,
        widget.workspace,
        several: widget.several,
        serverIcon: widget.serverIcon,
      );
      if (added.isNotEmpty && mounted) widget.onImages(added);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _pick() => widget.session.dialogs.images(
    several: widget.several,
    onUse: widget.onImages,
  );

  static const BoxStyle _line = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    columnGap: Length.px(2),
    shrink: 0,
  );

  @override
  Widget build(BuildContext context) {
    final String pick = widget.several
        ? huiText('Add images')
        : huiText('Choose an image');
    final String upload = widget.serverIcon
        ? huiText('Upload 64 x 64')
        : huiText('Upload');
    return StyledBox(
      styles: const <BoxStyle>[_line],
      children: widget.named
          ? <Widget>[
              Button.ghost(
                label: pick,
                icon: ArcaneIcon.plus(size: IconSize.sm),
                size: ButtonSize.sm,
                onPressed: _pick,
              ),
              Button.ghost(
                label: upload,
                icon: ArcaneIcon.upload(size: IconSize.sm),
                size: ButtonSize.sm,
                loading: _busy,
                loadingLabel: huiText('Reading'),
                onPressed: _busy ? null : _upload,
              ),
            ]
          : <Widget>[
              IconButton(
                icon: ArcaneIcon.images(size: IconSize.sm),
                size: ButtonSize.iconSm,
                tooltip: pick,
                semanticLabel: pick,
                onPressed: _pick,
              ),
              IconButton(
                icon: ArcaneIcon.upload(size: IconSize.sm),
                size: ButtonSize.iconSm,
                tooltip: upload,
                semanticLabel: upload,
                disabled: _busy,
                onPressed: _busy ? null : _upload,
              ),
            ],
    );
  }
}

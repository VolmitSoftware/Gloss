import 'dart:async';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../frame/dialog_box.dart';
import '../frame/dialogs.dart';
import '../frame/kit_words.dart';
import '../frame/reading_order.dart';
import '../l10n/hui_localizations.dart';
import '../library/row_parts.dart' show Fills;
import '../logic/image_paths.dart' show huiFormatBytes;
import '../services/image_library.dart';
import '../services/player_skin_source.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import '../stage/sprite_view.dart';
import '../state/workspace.dart';
import 'dialog_parts.dart';
import 'image_use.dart';

/// The pictures of the workspace. With [onUse] one of them is chosen.
class ImagesDialog extends StatefulWidget {
  const ImagesDialog({this.onUse, this.several = false, super.key});

  /// With it the dialog is a picker and closes after the choice.
  final void Function(List<StoredImage> images)? onUse;

  /// Whether several can be chosen, such as the frames of an animation.
  final bool several;

  static const String searchId = 'images-search';
  static const String headId = 'images-head';
  static const String uploadId = 'images-upload';

  /// The longest name of a player.
  static const int nameLimit = 16;

  @override
  State<ImagesDialog> createState() => _ImagesDialogState();
}

class _ImagesDialogState extends State<ImagesDialog> {
  final ImageUse _use = ImageUse();
  OpenWorkspace? _open;
  String _query = '';
  String _player = '';
  bool _reads = false, _fetches = false;
  Set<String> _picked = <String>{};

  /// Why some files were not added, and how many there were.
  List<String> _refused = const <String>[];
  int _tried = 0;

  EditorSession get _session => EditorScope.of(context);
  ImageLibrary get _library => _open!.images;
  bool get _picks => widget.onUse != null;
  bool get _locked => _open!.readOnly;

  @override
  void didChangeDependencies() {
    if (_open != null) return;
    _open = _session.open;
    _open?.images.addListener(_changed);
  }

  @override
  void dispose() => _open?.images.removeListener(_changed);

  void _changed() {
    if (mounted) setState(() {});
  }

  // --- bringing pictures in -----------------------------------------------------------

  Future<void> _upload({required bool heads}) async {
    final Result<List<PageFile>>? picked = await _session.files?.pick(
      accept: const <String>['image/*'],
      several: true,
    );
    final List<PageFile> files = picked?.value ?? const <PageFile>[];
    if (!mounted || files.isEmpty) return;
    setState(() => _reads = true);
    final ImageAddOutcome outcome = heads
        ? await _library.addPlayerHeadsFromFiles(files)
        : await _library.addFromFiles(files);
    if (!mounted) return;
    setState(() => _reads = false);
    _tell(outcome, tried: files.length);
    _session.catchFocus(ImagesDialog.uploadId, gone: true);
  }

  Future<void> _fetchHead() async {
    if (_fetches) return;
    setState(() => _fetches = true);
    final PlayerSkinFetch found = await PlayerSkinSource(
      client: _session.host.web,
    ).fetch(_player.trim());
    if (!mounted) return;
    setState(() => _fetches = false);
    if (!found.isSuccess) {
      _session.messages.problem(found.message!, slot: 'images');
      return;
    }
    final ImageAddOutcome outcome = _library.addPlayerHeadFromSkin(
      username: found.username,
      skinPngDataUri: found.pngDataUri!,
    );
    if (!outcome.isSuccess) {
      _tell(outcome, tried: 1);
      return;
    }
    setState(() => _player = '');
    _mark(outcome.added);
    _session.messages.done(
      huiText('Added {path} from {host}', <String, Object?>{
        'path': outcome.added.single.path,
        'host': found.host,
      }),
      slot: 'images',
    );
  }

  /// Notes that a message has room for. The list shows the size of each image.
  static const int _mostNotes = 2;

  void _tell(ImageAddOutcome outcome, {required int tried}) {
    setState(() {
      _refused = outcome.errors;
      _tried = tried;
    });
    _mark(outcome.added);
    if (outcome.added.isEmpty) return;
    final String added = huiPlural(
      'images.added_count_short',
      outcome.added.length,
      oneEnglish: 'Added {count} image',
      otherEnglish: 'Added {count} images',
    );
    final int more = outcome.warnings.length - _mostNotes;
    final String text = outcome.warnings.isEmpty
        ? added
        : <String>[
            '$added.',
            ...outcome.warnings.take(_mostNotes),
            if (more > 0) '+$more',
          ].join(' ');
    outcome.warnings.isEmpty
        ? _session.messages.done(text, slot: 'images')
        : _session.messages.warn(text, slot: 'images');
  }

  /// What was just added is what somebody wants to use.
  void _mark(List<StoredImage> added) {
    if (!_picks || added.isEmpty) return;
    setState(
      () => _picked = <String>{
        for (final StoredImage image in widget.several ? added : added.take(1))
          image.path,
      },
    );
  }

  // --- choosing -----------------------------------------------------------------------

  void _pick(StoredImage image) {
    final List<StoredImage> frames = widget.several
        ? _library.animationFramesFor(image.path)
        : const <StoredImage>[];
    setState(
      () => _picked = <String>{
        image.path,
        for (final StoredImage frame in frames) frame.path,
      },
    );
  }

  void _useThem() {
    final List<StoredImage> images = <StoredImage>[
      for (final StoredImage image in _library.images)
        if (_picked.contains(image.path)) image,
    ];
    if (images.isEmpty) return;
    if (_library.animationFramesFor(images.first.path).isNotEmpty) {
      images.sort((StoredImage a, StoredImage b) => a.path.compareTo(b.path));
    }
    DialogScope.of(context).close();
    widget.onUse!(images);
  }

  void _rename(StoredImage image, String wanted) {
    final String? problem = renameImage(_open!, image.path, wanted);
    if (problem != null) _session.messages.problem(problem, slot: 'images');
  }

  // --- drawing ------------------------------------------------------------------------

  static const BoxStyle _column = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    rowGap: Length.px(8),
    minWidth: Length.zero,
    minHeight: Length.zero,
    grow: 1,
  );
  static const BoxStyle _head = BoxStyle(
    width: Length.px(180),
    on: <BoxOn>[
      BoxOn(
        BoxWhen.atMost(WorkSize.narrow),
        BoxStyle(width: Length.auto, grow: 1),
      ),
    ],
  );
  static const BoxStyle _byName = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    columnGap: Length.px(8),
    minWidth: Length.zero,
    on: <BoxOn>[
      BoxOn(BoxWhen.atMost(WorkSize.narrow), BoxStyle(width: Length.full)),
    ],
  );
  static const BoxStyle _gap = BoxStyle(grow: 1);

  @override
  Widget build(BuildContext context) {
    if (_open == null) return const SizedBox.shrink();
    final List<StoredImage> all = _library.images;
    final String query = _query.trim().toLowerCase();
    final List<StoredImage> images = query.isEmpty
        ? all
        : <StoredImage>[
            for (final StoredImage image in all)
              if (image.path.toLowerCase().contains(query)) image,
          ];
    int bytes = 0;
    for (final StoredImage image in all) {
      bytes += image.approximateBytes;
    }
    return DialogBox(
      title: huiText('Images'),
      width: 1040,
      actions: <Widget>[
        if (_picks) ...<Widget>[
          Button.outline(
            label: huiText('Cancel'),
            size: ButtonSize.sm,
            onPressed: DialogScope.of(context).close,
          ),
          Button(
            label: _picked.length > 1
                ? huiPlural(
                    'image_manager.use_frames',
                    _picked.length,
                    oneEnglish: 'Use {count} frame',
                    otherEnglish: 'Use {count} frames',
                  )
                : huiText('Use image'),
            size: ButtonSize.sm,
            disabled: _picked.isEmpty,
            onPressed: _picked.isEmpty ? null : _useThem,
          ),
        ],
      ],
      child: DialogRoom(
        height: 600,
        taken: _picks ? 150 : 80,
        child: StyledBox(
          styles: const <BoxStyle>[_column],
          children: <Widget>[
            if (all.isNotEmpty) ...<Widget>[
              DialogLine(
                children: <Widget>[
                  Expanded(
                    child: WorkSearch(
                      id: ImagesDialog.searchId,
                      label: huiText('Search images'),
                      clearLabel: huiText('Clear search'),
                      value: _query,
                      matches: query.isEmpty ? null : images.length,
                      onChanged: (String text) => setState(() => _query = text),
                    ),
                  ),
                  QuietText(
                    '${huiPlural('start.images', all.length, oneEnglish: '{count} image', otherEnglish: '{count} images')}, '
                    '${inOwnOrder(context, huiFormatBytes(bytes))}',
                  ),
                ],
              ),
              DialogLine(
                wraps: true,
                children: <Widget>[
                  ..._sources(first: false),
                  const StyledBox(styles: <BoxStyle>[_gap]),
                  Button.ghost(
                    label: huiText('Download all'),
                    icon: ArcaneIcon.fileArchive(size: IconSize.sm),
                    size: ButtonSize.sm,
                    onPressed: () => unawaited(saveImages(_session, _library)),
                  ),
                ],
              ),
            ],
            if (_refused.isNotEmpty)
              _Refused(
                _refused,
                tried: _tried,
                onClose: () {
                  setState(() => _refused = const <String>[]);
                  _session.catchFocus(ImagesDialog.uploadId);
                },
              ),
            if (all.isEmpty)
              WorkEmpty(
                title: _reads
                    ? huiText('Reading images')
                    : huiText('No images yet'),
                icon: ArcaneIcon.images,
                actions: _sources(first: true),
              )
            else if (images.isEmpty)
              WorkEmpty(
                title: huiText('Nothing matches'),
                icon: ArcaneIcon.search,
              )
            else
              Fills(child: _list(images)),
          ],
        ),
      ),
    );
  }

  /// Where images come from. Without any, Upload is what the dialog is for.
  List<Widget> _sources({required bool first}) => <Widget>[
    Button(
      id: ImagesDialog.uploadId,
      label: huiText('Upload'),
      icon: ArcaneIcon.upload(size: IconSize.sm),
      size: ButtonSize.sm,
      variant: first ? ButtonVariant.primary : ButtonVariant.outline,
      loading: _reads,
      loadingLabel: huiText('Reading'),
      disabled: _locked,
      onPressed: () => unawaited(_upload(heads: false)),
    ),
    Button.outline(
      label: huiText('Skin heads'),
      icon: ArcaneIcon.userRound(size: IconSize.sm),
      size: ButtonSize.sm,
      disabled: _locked || _reads,
      onPressed: () => unawaited(_upload(heads: true)),
    ),
    StyledBox(
      styles: const <BoxStyle>[_byName],
      children: <Widget>[
        StyledBox(
          styles: const <BoxStyle>[_head],
          children: <Widget>[
            WorkText(
              id: ImagesDialog.headId,
              label: huiText('Head by name'),
              placeholder: huiText('Head by name'),
              value: _player,
              readOnly: _locked,
              onChanged: (String text) => setState(
                () => _player = text.length > ImagesDialog.nameLimit
                    ? text.substring(0, ImagesDialog.nameLimit)
                    : text,
              ),
              onSubmitted: (String _) => unawaited(_fetchHead()),
            ),
          ],
        ),
        WorkTip(
          huiText(
            'Asks minotar.net, then mc-heads.net. Only the name is sent.',
          ),
        ),
        Button.outline(
          label: huiText('Add head'),
          size: ButtonSize.sm,
          loading: _fetches,
          loadingLabel: huiText('Loading'),
          disabled: _locked || _player.trim().isEmpty,
          onPressed: () => unawaited(_fetchHead()),
        ),
      ],
    ),
  ];

  Widget _list(List<StoredImage> images) {
    final Map<String, List<WorkspaceDoc>> users = _use.of(_open!.workspace);
    return WorkLongList(
      label: huiText('Images'),
      words: KitWords.list,
      rowHeight: 44,
      ids: <String>[for (final StoredImage image in images) image.path],
      selected: widget.several ? _picked : const <String>{},
      onSelected: widget.several
          ? (Set<String> picked) => setState(() => _picked = picked)
          : null,
      checks: widget.several && !PageWindow.of(context).hovers,
      onKey: (KeyPress press, String id) {
        if (_locked ||
            (press.key != BoxKey.delete && press.key != BoxKey.backspace)) {
          return false;
        }
        final StoredImage? image = _library.byPath(id);
        if (image != null) deleteImage(_session, _open!, image);
        return true;
      },
      row: (int index) => _row(
        images[index],
        users[images[index].path] ?? const <WorkspaceDoc>[],
      ),
    );
  }

  WorkRow _row(StoredImage image, List<WorkspaceDoc> users) {
    final String facts =
        '${image.width} x ${image.height}, '
        '${huiFormatBytes(image.approximateBytes)}';
    return WorkRow(
      id: 'image-${image.path}',
      name: image.path,
      leading: SpriteView(image.dataUri, size: 32),
      content: _ImageText(
        image.path,
        facts,
        warning: image.isOversized ? huiText('larger than recommended') : null,
      ),
      active: !widget.several && _picked.contains(image.path),
      onTap: _picks ? () => _pick(image) : null,
      onRename: _locked ? null : (String wanted) => _rename(image, wanted),
      renameLabel: huiText('Path'),
      keepsTools: true,
      tools: <Widget>[
        if (users.isNotEmpty)
          ArcaneDropdownMenu(
            trigger: Button.ghost(
              label: huiPlural(
                'images.used',
                users.length,
                oneEnglish: 'used by {count}',
                otherEnglish: 'used by {count}',
              ),
              semanticLabel:
                  '${image.path}: ${huiPlural('images.used', users.length, oneEnglish: 'used by {count}', otherEnglish: 'used by {count}')}',
              size: ButtonSize.sm,
            ),
            items: <ArcaneMenuItem>[
              for (final WorkspaceDoc doc in users.take(30))
                MenuItemAction(
                  label: doc.title,
                  onSelect: () {
                    _session.ui.closeAll();
                    _session.documents.open(doc.id);
                  },
                ),
            ],
          ),
      ],
      menuLabel: KitWords.menuOf,
      menu: <ArcaneMenuItem>[
        if (!_locked)
          WorkRenameItem(
            label: huiText('Rename'),
            icon: ArcaneIcon.pencil(size: IconSize.sm),
          ),
        MenuItemAction(
          label: huiText('Download'),
          icon: ArcaneIcon.download(size: IconSize.sm),
          onSelect: () => unawaited(saveImage(_session, image)),
        ),
        if (!_locked)
          MenuItemAction(
            label: huiText('Delete'),
            icon: ArcaneIcon.trash2(size: IconSize.sm),
            destructive: true,
            onSelect: () => deleteImage(_session, _open!, image),
          ),
      ],
    );
  }
}

class _ImageText extends StatelessWidget {
  const _ImageText(this.path, this.facts, {this.warning});

  final String path, facts;
  final String? warning;

  static const BoxStyle _box = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    minWidth: Length.zero,
    leading: 1.35,
  );
  static const BoxStyle _path = BoxStyle(
    whiteSpace: WhiteSpace.nowrap,
    overflowX: BoxOverflow.hidden,
    ellipsis: true,
  );
  static const BoxStyle _facts = BoxStyle(
    display: BoxDisplay.flex,
    columnGap: Length.px(8),
    whiteSpace: WhiteSpace.nowrap,
    overflowX: BoxOverflow.hidden,
  );

  @override
  Widget build(BuildContext context) => StyledBox(
    tag: BoxTag.span,
    styles: const <BoxStyle>[_box],
    children: <Widget>[
      StyledBox.text(
        path,
        reading: BoxReading.ofText,
        styles: const <BoxStyle>[_path],
      ),
      StyledBox(
        tag: BoxTag.span,
        styles: const <BoxStyle>[_facts],
        children: <Widget>[
          QuietText(facts, reading: BoxReading.ofText),
          if (warning case final String warning)
            QuietText(warning, tone: WorkTone.warning),
        ],
      ),
    ],
  );
}

/// The files that were not added, with the reasons.
class _Refused extends StatelessWidget {
  const _Refused(this.reasons, {required this.tried, required this.onClose});

  final List<String> reasons;
  final int tried;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => StyledBox(
    semantics: const BoxSemantics(role: BoxRole.alert),
    styles: <BoxStyle>[
      const BoxStyle(
        padding: Insets.symmetric(
          horizontal: Length.px(8),
          vertical: Length.px(4),
        ),
        corners: BoxCorners.all(Length.px(4)),
        maxHeight: Length.px(140),
        overflowY: BoxOverflow.auto,
        shrink: 0,
      ),
      BoxStyle(background: WorkColors.of(context).inset),
    ],
    children: <Widget>[
      DialogLine(
        children: <Widget>[
          Expanded(
            child: QuietText(
              huiText(
                '{refused} of {count} images were not added',
                <String, Object?>{'refused': reasons.length, 'count': tried},
              ),
              tone: WorkTone.problem,
              size: 13,
            ),
          ),
          IconButton(
            icon: ArcaneIcon.x(size: IconSize.sm),
            size: ButtonSize.iconSm,
            tooltip: huiText('Close'),
            onPressed: onClose,
          ),
        ],
      ),
      for (final String reason in reasons)
        StyledBox.text(reason, tag: BoxTag.p),
    ],
  );
}

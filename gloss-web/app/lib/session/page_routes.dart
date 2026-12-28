part of 'editor_session.dart';

/// The addresses of the editor. The part behind the # says which place is
/// open, and nothing else: a tab, a part or a dialog is not in it.
extension EditorRoutes on EditorSession {
  /// Goes to [hash] and opens what it names. `replace` corrects the address
  /// instead of adding a step to the history.
  void go(String hash, {bool replace = false}) {
    _write(hash, replace: replace);
    _openAddress(hash);
  }

  /// The address of the open document, or of [documentId] in the open
  /// workspace, for Copy link.
  String linkOf([String? documentId]) =>
      host.page.link(_hashOf(_open!, documentId ?? _open!.workspace.activeId));

  String get _address {
    final String path = '${host.routes.location}';
    return path.startsWith('#') ? path : '#$path';
  }

  void _write(String hash, {bool replace = false}) {
    _applied = hash;
    host.routes.write(Uri.parse(hash.substring(1)), replace: replace);
  }

  /// Back, forward, or an address that somebody typed.
  void _addressChanged() {
    final String hash = _address;
    if (hash == _applied) return;
    _openAddress(hash);
  }

  void _openAddress(String hash) {
    if (_opening) return;
    _applied = hash;
    final WorkspaceRouteResult parsed = parseWorkspaceRoute(hash);
    switch (parsed.route) {
      case WorkspaceStartRoute():
        _leaveTo(Place.start);
      case WorkspacePairRoute(:final String code, :final String? serverId):
        _pairServerId = serverId;
        if (code.isNotEmpty) {
          _pairCode = code;
          // The secret stays out of the history and out of pictures.
          _write('#/pair', replace: true);
        }
        _leaveTo(Place.pair);
      case WorkspaceLocalRoute():
        unawaited(_openLocal());
      case WorkspaceDocumentRoute(
        :final String workspaceId,
        :final String documentId,
      ):
        if (_isLocal(workspaceId)) {
          unawaited(_openLocal(documentId: documentId));
        }
      case WorkspaceWorldRoute(:final String workspaceId):
        if (_isLocal(workspaceId)) unawaited(_openLocal(world: true));
      case ServerWorldRoute(:final String serverId):
        unawaited(_openServer(serverId, world: true));
      case WorkspaceServerRoute(
        :final String serverId,
        :final String? documentId,
      ):
        unawaited(_openServer(serverId, documentId: documentId));
      case WorkspaceMenuImportRoute(
        :final WorkspaceMenuImportEnvelope envelope,
      ):
        _handover = envelope;
        unawaited(_openLocal().then((void _) => _showHandover()));
      case null:
        _reportLink(
          parsed.error ?? huiText('The editor link is not supported.'),
        );
        _leaveTo(Place.start);
    }
  }

  /// Whether [workspaceId] is the workspace of this browser. If not, it says so
  /// and opens that one.
  bool _isLocal(String workspaceId) {
    if (workspaceId == _local?.id) return true;
    _reportLink(
      huiText(
        'That link belongs to a different local workspace. Import its workspace bundle first.',
      ),
    );
    unawaited(_openLocal());
    return false;
  }

  /// Shows [place]. A workspace that is still being read is not opened any
  /// more, or it would take the page back.
  void _leaveTo(Place place) {
    _openTicket++;
    if (_open == null) _handover = null;
    _show(place);
  }

  void _reportLink(String text) => _linkProblem = text;

  /// The code of a pairing link was used or thrown away.
  void leavePair([String hash = '#/']) {
    _pairCode = '';
    _pairServerId = null;
    go(hash);
  }

  static String _hashOf(OpenWorkspace workspace, String? documentId) {
    final String? serverId = workspace.serverId;
    if (serverId != null) return serverWorkspaceHash(serverId, documentId);
    return documentId == null
        ? '#/workspace'
        : workspaceDocumentHash(workspace.workspace.id, documentId);
  }

  static String _worldHashOf(OpenWorkspace workspace) =>
      switch (workspace.serverId) {
        final String serverId => serverWorldHash(serverId),
        null => workspaceWorldHash(workspace.workspace.id),
      };

  /// Shows all documents at once in the middle.
  void showWorld() => _inWorld(true);

  /// Shows the open document alone again.
  void leaveWorld() => _inWorld(false);

  void _inWorld(bool world) {
    if (_open == null || ui.inWorld == world) return;
    ui.inWorld = world;
    _followDocument();
    _namePage();
    _leaveHiddenDocument();
  }

  /// Shows the settings of the document [id] beside the World, or the list of
  /// everything in it for null.
  void pickInWorld(String? id) {
    if (id != null) _open?.store.openDocument(id);
    ui.worldPick = id;
  }

  /// Keeps the address on the World or on the open document.
  void _followDocument({bool replace = false}) {
    final OpenWorkspace? workspace = _open;
    ui.documentOpened(workspace?.workspace.activeId);
    catchFocus(Places.middle);
    if (_opening ||
        _handover != null ||
        workspace == null ||
        _place != Place.editor) {
      return;
    }
    final String hash = ui.inWorld
        ? _worldHashOf(workspace)
        : _hashOf(workspace, workspace.workspace.activeId);
    final String current = _address;
    if (current == hash) return;
    _write(
      hash,
      // An address that names less than the document is made complete, not
      // left behind as a step.
      replace:
          replace ||
          current.startsWith('#/import/menu/') ||
          current == '#/workspace' ||
          current.startsWith('#/server/') &&
              !current.contains('/document/') &&
              !current.endsWith('/world'),
    );
  }

  void _showHandover() {
    final WorkspaceMenuImportEnvelope? envelope = _handover;
    if (envelope != null && _open != null) dialogs.import(handover: envelope);
  }

  /// Import closed, with the menu of the server taken in or not.
  void endHandover() {
    if (_handover == null) return;
    _handover = null;
    _followDocument(replace: true);
  }
}

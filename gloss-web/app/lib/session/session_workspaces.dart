part of 'editor_session.dart';

/// Opening and closing workspaces, and the lock that lets one tab edit each.
extension EditorWorkspaces on EditorSession {
  /// This editor once more over [workspace], for a stage off the page. It
  /// never starts, so it hears nothing of the browser and writes nothing. Its
  /// clock stands.
  EditorSession beside(OpenWorkspace workspace) {
    final EditorSession copy = EditorSession(host, clock: () => 0)
      .._catalogs = _catalogs
      .._mode = EditorMode.advanced
      .._open = workspace
      .._place = Place.editor;
    copy.playback.stands = true;
    copy.ui
      ..documentOpened(workspace.workspace.activeId)
      ..addListener(copy._partMoved);
    return copy;
  }

  /// Opens the workspace of this browser: the one the page read at its start,
  /// a fresh reading after that.
  Future<void> _openLocal({
    String? documentId,
    bool world = false,
    bool again = false,
    bool keepLock = false,
  }) async {
    final OpenWorkspace? current = _open;
    if (!again && current != null && !current.isServer) {
      _openDocument(current, documentId, world: world);
      _show(Place.editor);
      return;
    }
    final int ticket = ++_openTicket;
    _closeWorkspace(keepLock: keepLock);
    if (!_localIsFresh || _local!.requiresReload) {
      _openingName = huiText('This browser');
      _show(Place.opening);
      await _written;
      final (Workspace, ImageLibrary) read = await _readWorkspace(
        Workspace.storageKey,
      );
      if (_disposed || ticket != _openTicket) {
        read.$1.dispose();
        return;
      }
      _keepLocal(read);
    }
    _localIsFresh = false;
    final EditorStore store = EditorStore(
      workspace: _local,
      images: _localImages,
      filters: host.filters,
    )..setCatalogs(_catalogs);
    await _adopt(
      OpenWorkspace(
        workspace: _local!,
        images: _localImages!,
        store: store,
        ofTab: host.session,
      ),
      documentId: documentId,
      world: world,
      held: keepLock,
    );
  }

  /// Opens the copy of a paired server's workspace and starts to talk to the
  /// server.
  Future<void> _openServer(
    String serverId, {
    String? documentId,
    bool world = false,
    bool again = false,
    bool keepLock = false,
  }) async {
    final OpenWorkspace? current = _open;
    if (!again && current != null && current.serverId == serverId) {
      _openDocument(current, documentId, world: world);
      _show(Place.editor);
      return;
    }
    final ServerProfile? profile = servers.server(serverId);
    if (profile == null) {
      _reportLink(
        huiText('This browser is not paired with that server. Pair it again.'),
      );
      go('#/', replace: true);
      return;
    }
    final int ticket = ++_openTicket;
    _closeWorkspace(keepLock: keepLock);
    _openingName = profile.name;
    _show(Place.opening);
    await _written;
    final (Workspace workspace, ImageLibrary images) = await _readWorkspace(
      Workspace.serverStorageKey(serverId),
    );
    if (_disposed || ticket != _openTicket) {
      workspace.dispose();
      return;
    }
    final EditorStore store = EditorStore(
      workspace: workspace,
      images: images,
      seedDocument: false,
      filters: host.filters,
    )..setCatalogs(_catalogs);
    final EditorSyncController sync = EditorSyncController(
      store: store,
      images: images,
      hub: servers,
      serverId: serverId,
      bindings: EditorSyncBindingStore.kept(host.storage),
      confirm: _askDeletes,
      toast: _toastFromSync,
      onArrived: (List<ArrivedDocument> documents) =>
          announce(Arrival.server, documents),
      origin: host.page.origin,
    );
    await _adopt(
      OpenWorkspace(
        workspace: workspace,
        images: images,
        store: store,
        ofTab: host.session,
        serverId: serverId,
        sync: sync,
      ),
      documentId: documentId,
      world: world,
      held: keepLock,
    );
  }

  /// Both from one repository, so that they see each other's writes.
  Future<(Workspace, ImageLibrary)> _readWorkspace(String key) async {
    final Workspace workspace = await Workspace.open(
      repository: host.openWorkspaces(),
      key: key,
    );
    return (
      workspace,
      await ImageLibrary.open(
        workspaceId: workspace.id,
        repository: workspace.repository,
        codec: host.images,
      ),
    );
  }

  /// Takes the workspace of this browser as it was read just now.
  void _keepLocal((Workspace, ImageLibrary) read) {
    _local?.dispose();
    _local = read.$1;
    _localImages = read.$2;
  }

  /// Asks before a publish that deletes much. Changes names what it deletes.
  Future<bool> _askDeletes({
    required String title,
    required String confirmLabel,
    String? message,
    bool destructive = false,
  }) => dialogs.ask(
    title: title,
    confirmLabel: confirmLabel,
    message: message,
    destructive: destructive,
    other: huiText('Show them'),
    onOther: () => ui.showTab(SideTab.changes),
  );

  void _toastFromSync(
    String message, {
    bool error = false,
    bool review = false,
  }) {
    if (error) {
      messages.problem(message, slot: 'server');
      return;
    }
    messages.done(
      message,
      slot: 'server',
      action: review
          ? ToastAction(
              label: huiText('Show changes'),
              onPressed: () => ui.showTab(SideTab.changes),
            )
          : null,
    );
  }

  /// Makes [workspace] the open one. Unless this tab holds its lock already,
  /// it asks for it: writing and talking to the server start once it has it,
  /// and while another tab has it everything can only be looked at. Ends when
  /// the page knows which of the two it is.
  Future<void> _adopt(
    OpenWorkspace workspace, {
    String? documentId,
    bool world = false,
    bool held = false,
  }) async {
    if (!held) {
      workspace.asking = true;
      workspace.workspace.pauseWrites();
    }
    _open = workspace;
    workspace.lists = (WorkspaceDoc document) =>
        listedInMode(document, advanced: advanced);
    ui.workspaceChanged();
    workspace.workspace.addListener(_workspaceChanged);
    workspace.store.addListener(_selectionMoved);
    workspace.store
      ..onError = messages.problem
      ..onInfo = messages.note
      ..onImported = (List<ArrivedDocument> documents, String? message) =>
          announce(Arrival.imported, documents, message);
    _openDocument(workspace, documentId, world: world);
    _leaveHiddenDocument();
    final Completer<void> answered = Completer<void>();
    void answer() {
      if (!answered.isCompleted) answered.complete();
    }

    if (held) {
      workspace.sync?.start();
      answer();
    } else {
      final String name = workspace.lockName;
      host.tabs.hold(
        name,
        TabLockEvents(
          onHeld: () {
            unawaited(_lockHeld(name));
            answer();
          },
          onWaiting: () {
            _lockWaiting(name);
            answer();
          },
          onLost: () => _lockLost(name),
        ),
      );
    }
    _show(Place.editor);
    _followDocument(replace: true);
    await answered.future;
  }

  void _openDocument(
    OpenWorkspace workspace,
    String? documentId, {
    required bool world,
  }) {
    ui.inWorld = world;
    if (documentId == null) return;
    _opening = true;
    final bool opened = workspace.store.openDocument(documentId);
    _opening = false;
    ui.documentOpened(workspace.workspace.activeId);
    if (!opened) {
      _reportLink(huiText('That linked document is not in this workspace.'));
    }
  }

  void _workspaceChanged() {
    _followDocument();
    _namePage();
    _leaveHiddenDocument();
  }

  OpenWorkspace? _locked(String name) {
    final OpenWorkspace? workspace = _open;
    return !_disposed && workspace != null && workspace.lockName == name
        ? workspace
        : null;
  }

  Future<void> _lockHeld(String name) async {
    final OpenWorkspace? workspace = _locked(name);
    if (workspace == null) return;
    if (!workspace.waiting) {
      workspace.asking = false;
      workspace.workspace.resumeWrites();
      workspace.sync?.start();
      return;
    }
    // The other tab let go. Its last write gets a moment to land, then this
    // tab reads what it wrote and edits on, keeping the lock.
    await Future<void>.delayed(const Duration(milliseconds: 150));
    if (!identical(_locked(name), workspace)) return;
    if (_place != Place.editor) {
      // Nobody looks at it now. The next visit reads it.
      _closeWorkspace();
      return;
    }
    await _openAgain(workspace, keepLock: true);
  }

  void _lockWaiting(String name) {
    final OpenWorkspace? workspace = _locked(name);
    if (workspace == null) return;
    workspace
      ..asking = false
      ..waiting = true;
    workspace.workspace.pauseWrites();
    workspace.sync?.owned = false;
    notifyListeners();
  }

  Future<void> _lockLost(String name) async {
    _locked(name)?.store.flushAutosave(notify: false);
    _lockWaiting(name);
  }

  Future<void> _openAgain(OpenWorkspace workspace, {bool keepLock = false}) {
    final String? document = workspace.workspace.activeId;
    final String? serverId = workspace.serverId;
    final bool world = ui.inWorld;
    return serverId == null
        ? _openLocal(
            documentId: document,
            world: world,
            again: true,
            keepLock: keepLock,
          )
        : _openServer(
            serverId,
            documentId: document,
            world: world,
            again: true,
            keepLock: keepLock,
          );
  }

  /// Reads the open workspace from the browser again.
  Future<void> reload() async {
    final OpenWorkspace? workspace = _open;
    if (workspace == null) return;
    // Letting go of the lock would hand it to the next tab in line.
    await _openAgain(workspace, keepLock: !workspace.waiting);
  }

  /// Takes the workspace from the tab that edits it.
  void editHere() {
    final OpenWorkspace? workspace = _open;
    if (workspace != null && workspace.waiting) {
      host.tabs.takeOver(workspace.lockName);
    }
  }

  void _closeWorkspace({bool keepLock = false}) {
    final OpenWorkspace? workspace = _open;
    if (workspace == null) return;
    _open = null;
    messages.dropUndo();
    workspace.workspace.removeListener(_workspaceChanged);
    workspace.store.removeListener(_selectionMoved);
    if (!workspace.waiting) workspace.store.flushAutosave(notify: false);
    if (!keepLock) host.tabs.release(workspace.lockName);
    workspace.dispose();
    final String? serverId = workspace.serverId;
    if (serverId != null) unawaited(servers.release(serverId));
    _written = _written.then((void _) => _finishWrites(workspace));
  }

  /// A write that waits for another one still needs the repository. The
  /// workspace of this browser stays for Start, which counts it.
  Future<void> _finishWrites(OpenWorkspace workspace) async {
    await workspace.workspace.writesSettled;
    await workspace.images.writesSettled;
    if (workspace.isServer) workspace.workspace.dispose();
  }

  /// Opens the workspace of this browser and then does [then], for what Start
  /// offers.
  Future<void> openLocalAnd(void Function() then) async {
    _write('#/workspace');
    await _openLocal();
    if (!_disposed && _open?.serverId == null) then();
  }

  /// Takes the workspace of a forgotten server out of this browser.
  Future<void> _eraseWorkspace(String serverId) async {
    EditorSyncBindingStore.kept(host.storage).clear(serverId);
    final (Workspace workspace, ImageLibrary images) = await _readWorkspace(
      Workspace.serverStorageKey(serverId),
    );
    images.removeAll();
    await images.writesSettled;
    await workspace.replacePortableState(<String, dynamic>{
      'schemaVersion': Workspace.schemaVersion,
      'workspaceId': workspace.id,
      'folders': const <Object?>[],
      'documents': const <Object?>[],
      'activeDocumentId': null,
    });
    workspace.dispose();
  }

  /// Forgets the server at once. While the message with Undo stands, the
  /// pairing and the workspace can come back; after it both are gone.
  void forgetServer(String serverId) {
    final ServerProfile? server = servers.server(serverId);
    if (server == null) return;
    final EditorSyncController? sync = _open?.serverId == serverId
        ? _open!.sync
        : null;
    final int changes = sync == null
        ? 0
        : sync.pendingChangeCount + sync.choiceCount;
    final String? address = sync == null ? null : _address;
    if (address != null) {
      _closeWorkspace();
      go('#/');
    }
    final ForgottenServer gone = servers.forget(serverId)!;
    messages.undo(
      changes == 0
          ? huiText('Forgot {server}', <String, Object?>{'server': server.name})
          : huiPlural(
              'server.forgot_changes',
              changes,
              oneEnglish: 'Forgot {server} and {count} unpublished change',
              otherEnglish: 'Forgot {server} and {count} unpublished changes',
              arguments: <String, Object?>{'server': server.name},
            ),
      () {
        servers.restore(gone);
        if (address != null && _place == Place.start) go(address);
      },
      whenGone: () => unawaited(servers.end(gone)),
    );
  }

  /// Another tab forgot the server whose workspace is open here.
  void _serversChanged() {
    final OpenWorkspace? workspace = _open;
    final String? serverId = workspace?.serverId;
    if (serverId == null || servers.server(serverId) != null) return;
    _closeWorkspace();
    go('#/', replace: true);
    messages.note(
      huiText('Another tab forgot {server}', <String, Object?>{
        'server': workspace!.name,
      }),
    );
  }

  /// Sends every change that needs no choice to the server.
  Future<void> publish() async => _open?.sync?.publish();

  /// Puts [text] on the clipboard through the page and says so. When the
  /// browser refuses, the answer offers [instead], a download of the same.
  Future<void> copy(
    String text, {
    String? done,
    void Function()? instead,
  }) async {
    final bool copied = await (window?.copy(text) ?? Future<bool>.value(false));
    if (_disposed) return;
    if (copied) {
      messages.done(done ?? huiText('Copied'), slot: 'copy');
    } else {
      messages.problem(
        huiText('The browser refused the clipboard.'),
        slot: 'copy',
        action: instead == null
            ? null
            : ToastAction(label: huiText('Download'), onPressed: instead),
      );
    }
  }

  /// The text on the clipboard. Null, and a message, when the browser does not
  /// give it. Some never answer while the page does not have the focus.
  Future<String?> paste() async {
    final Result<String>? result = await services
        ?.call(Operation.paste, null)
        .timeout(
          const Duration(milliseconds: 1200),
          onTimeout: () =>
              const Result<String>.problem(ServiceStatus.unavailable),
        );
    if (_disposed) return null;
    if (result == null || !result.ok) {
      messages.problem(
        huiText('The browser refused the clipboard.'),
        slot: 'copy',
      );
      return null;
    }
    return result.value;
  }
}

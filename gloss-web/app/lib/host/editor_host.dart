import 'package:arcane_ui/arcane_ui.dart' show RouteHistory;
import 'package:http/http.dart' as http;
import 'package:mcp_link/mcp_link.dart' show LinkHost;

import '../l10n/hui_localizations.dart' show HuiLocale;
import '../services/server/server_profiles.dart' show KeyValueStore;
import '../services/server/transport.dart' show ConnectionPath, ServerTransport;
import '../services/storage_service.dart' show PageStorage;
import '../services/tab_lock.dart';
import '../stage/stage_pictures.dart';
import '../stage/world_pack.dart';
import '../state/workspace_repository.dart';
import 'app_files.dart';
import 'chat_filters.dart';
import 'host_images.dart';
import 'page_pictures.dart';

export 'app_files.dart';
export 'chat_filters.dart';
export 'host_images.dart';

/// Everything the editor needs from the place it runs in: the browser on the
/// page, `MemoryHost` in tests.
abstract interface class EditorHost {
  AppFiles get files;

  /// localStorage as it is, for `StorageService` and what the settings say
  /// about the space it takes. Pairings go through [local].
  PageStorage get storage;
  KeyValueStore get local;
  KeyValueStore get session;

  /// False in a private window: what is written lasts as long as the page.
  bool get keepsStorage;

  /// The stored workspaces, opened anew for every workspace: a conflict with
  /// another tab lasts as long as the workspace that ran into it.
  WorkspaceRepository openWorkspaces();
  TabLock get tabs;
  RouteHistory get routes;
  HostPage get page;
  HostImages get images;
  StagePictures get pictures;
  WorldPack get world;
  ChatFilters get filters;

  /// For a program on the same computer.
  LinkHost get link;
  PagePictures get pagePictures;

  /// For the skins of minotar.net and mc-heads.net.
  http.Client get web;

  /// The `HubTransportFactory` of `server_hub.dart`.
  Future<ServerTransport> connect(
    ConnectionPath path,
    String url,
    String fingerprint,
  );
}

/// The page around the editor, where `PageWindow` does not have it. Every
/// `on...` returns the function that ends it.
abstract interface class HostPage {
  /// `null` as text when the page runs from disk, as the browser says it.
  String get origin;
  bool get fromDisk;

  /// The whole address of a place, for Copy link: `link('#/workspace')`.
  String link(String hash);
  String get userAgent;

  /// The most wanted one first.
  List<String> get languages;

  /// The time of day in milliseconds, which the stages play by.
  int get now;
  bool get prefersDark;
  bool get reducesMotion;

  /// [prefersDark] or [reducesMotion] changed.
  void Function() onPreference(void Function() listener);

  /// The page closes, or goes to the background and may be ended there.
  void Function() onExit(void Function() listener);

  /// The page closes. It has no time left for an answer.
  void Function() onClose(void Function() listener);

  /// The page is in front again, or the network is back.
  void Function() onWake(void Function() listener);

  /// What the tab, the history and a bookmark call the page.
  set title(String title);

  /// What the document says about itself: language, direction, the name of the
  /// editor, description, manifest and the colours the page starts with.
  void stamp({
    required HuiLocale locale,
    required String title,
    required String description,
    required String manifestPath,
    required bool dark,
  });
  void reload();
}

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:arcane_ui/arcane_ui.dart' show MemoryHistory;
import 'package:gloss_editor/host/editor_host.dart';
import 'package:gloss_editor/l10n/hui_localizations.dart' show HuiLocale;
import 'package:gloss_editor/services/server/server_profiles.dart'
    show KeyValueStore;
import 'package:gloss_editor/services/server/storage_area.dart';
import 'package:gloss_editor/services/server/transport.dart';
import 'package:gloss_editor/services/storage_service.dart';
import 'package:gloss_editor/services/tab_lock.dart';
import 'package:gloss_editor/stage/brush.dart';
import 'package:gloss_editor/stage/stage_pictures.dart';
import 'package:gloss_editor/stage/world_models.dart';
import 'package:gloss_editor/stage/world_pack.dart';
import 'package:gloss_editor/state/notifier.dart';
import 'package:gloss_editor/state/workspace_repository.dart';
import 'package:http/http.dart' as http;

import 'memory_page_pictures.dart';
import 'repositories.dart';
import 'test_link.dart';

typedef HostConnect = Future<ServerTransport> Function(
  ConnectionPath path,
  String url,
  String fingerprint,
);

/// The editor without a browser, for tests. It starts empty: no stored values,
/// no pictures, a world pack that is there. [wake], [exit], [close] and [otherTab] do
/// what a browser does by itself.
final class MemoryHost implements EditorHost {
  MemoryHost({
    MemoryStorage? storage,
    this.files = const DiskFiles(),
    this.keepsStorage = true,
    WorkspaceRepository Function()? workspaces,
    this.tabs = const SoleTabLock(),
    MemoryHistory? routes,
    MemoryPage? page,
    this.images = const NoHostImages(),
    MemoryPictures? pictures,
    MemoryWorldPack? world,
    this.filters = const NoChatFilters(),
    http.Client? web,
    HostConnect? connect,
  }) : storage = storage ?? MemoryStorage(),
       routes = routes ?? MemoryHistory(),
       page = page ?? MemoryPage(),
       pictures = pictures ?? MemoryPictures(),
       world = world ?? MemoryWorldPack(),
       web = web ?? _NoWeb(),
       _workspaces = workspaces ?? LocalStorageWorkspaceRepository.new,
       _connect = connect ?? _unreachable {
    StorageService.area = this.storage;
  }

  static Future<ServerTransport> _unreachable(
    ConnectionPath path,
    String url,
    String fingerprint,
  ) async => throw TransportFailure(path, 'unreachable');

  @override
  final AppFiles files;
  @override
  final MemoryStorage storage;
  @override
  final bool keepsStorage;
  @override
  final TabLock tabs;
  @override
  final MemoryHistory routes;
  @override
  final MemoryPage page;
  @override
  final HostImages images;
  @override
  final MemoryPictures pictures;
  @override
  final MemoryWorldPack world;
  @override
  final ChatFilters filters;
  @override
  final TestLink link = TestLink();
  @override
  final MemoryPagePictures pagePictures = MemoryPagePictures();
  @override
  final http.Client web;
  final WorkspaceRepository Function() _workspaces;
  final HostConnect _connect;

  final StreamController<String?> _otherTabs =
      StreamController<String?>.broadcast(sync: true);

  @override
  late final KeyValueStore local = StorageAreaKeyValueStore(
    storage,
    otherTabs: _otherTabs.stream,
  );

  @override
  final KeyValueStore session = StorageAreaKeyValueStore(MemoryStorage());

  @override
  WorkspaceRepository openWorkspaces() => _workspaces();

  @override
  Future<ServerTransport> connect(
    ConnectionPath path,
    String url,
    String fingerprint,
  ) => _connect(path, url, fingerprint);

  /// The tab comes to the front, or the network is back.
  void wake() => page._tell(page._wake);

  /// The tab goes to the background.
  void exit() => page._tell(page._exit);

  /// The tab closes.
  void close() {
    exit();
    page._tell(page._close);
  }

  /// Another tab writes to localStorage. A null [value] removes [key].
  void otherTab(String key, String? value) {
    if (value == null) {
      storage.removeItem(key);
    } else {
      storage.setItem(key, value);
    }
    _otherTabs.add(key);
  }
}

/// The files of `web/web`, with the languages where `tool/site.py` takes them
/// from. Tests run in the folder of the app.
final class DiskFiles extends AppFiles {
  const DiskFiles({this.web = '../web/web', this.languages = 'l10n'});

  final String web;
  final String languages;

  static const String _languages = 'languages/';

  @override
  Future<Uint8List> read(String path) => File(
    path.startsWith(_languages)
        ? '$languages/${path.substring(_languages.length)}'
        : '$web/$path',
  ).readAsBytes();

  @override
  Future<String> picture(String path) async => path;
}

/// What [HostPage.stamp] was told last.
typedef PageStamp = ({
  HuiLocale locale,
  String title,
  String description,
  String manifestPath,
  bool dark,
});

final class MemoryPage implements HostPage {
  MemoryPage({
    this.origin = 'https://gloss.volmitsoftware.com',
    this.fromDisk = false,
    this.userAgent = 'test',
    this.languages = const <String>['en-US'],
    this._prefersDark = false,
    this._reducesMotion = false,
  });

  final Set<void Function()> _preference = <void Function()>{};
  final Set<void Function()> _exit = <void Function()>{};
  final Set<void Function()> _close = <void Function()>{};
  final Set<void Function()> _wake = <void Function()>{};
  bool _prefersDark;
  bool _reducesMotion;

  PageStamp? stamped;
  @override
  String title = '';
  int reloads = 0;

  @override
  final String origin;
  @override
  final bool fromDisk;
  @override
  final String userAgent;
  @override
  final List<String> languages;

  /// Whoever drives the page says how much time has passed on it.
  Duration Function() passed = () => Duration.zero;

  static final int _morning = DateTime.utc(
    2026,
    1,
    1,
    9,
  ).millisecondsSinceEpoch;
  @override
  int get now => _morning + passed().inMilliseconds;

  @override
  bool get prefersDark => _prefersDark;
  @override
  bool get reducesMotion => _reducesMotion;

  /// The person changes the settings of the system.
  void prefer({bool? dark, bool? lessMotion}) {
    _prefersDark = dark ?? _prefersDark;
    _reducesMotion = lessMotion ?? _reducesMotion;
    _tell(_preference);
  }

  void _tell(Set<void Function()> listeners) {
    for (final void Function() listener in listeners.toList(growable: false)) {
      listener();
    }
  }

  static void Function() _join<T>(Set<T> listeners, T listener) {
    listeners.add(listener);
    return () => listeners.remove(listener);
  }

  @override
  String link(String hash) => '$origin/$hash';
  @override
  void Function() onPreference(void Function() listener) =>
      _join(_preference, listener);
  @override
  void Function() onExit(void Function() listener) => _join(_exit, listener);
  @override
  void Function() onClose(void Function() listener) => _join(_close, listener);
  @override
  void Function() onWake(void Function() listener) => _join(_wake, listener);

  @override
  void stamp({
    required HuiLocale locale,
    required String title,
    required String description,
    required String manifestPath,
    required bool dark,
  }) => stamped = (
    locale: locale,
    title: title,
    description: description,
    manifestPath: manifestPath,
    dark: dark,
  );

  @override
  void reload() => reloads++;
}

final class MemoryPicture implements StagePicture {
  const MemoryPicture(this.width, this.height, {this.name});

  @override
  final double width;
  @override
  final double height;

  /// Tells it from others in what a [RecordingBrush] kept.
  final String? name;
}

/// Pictures with a size and nothing else.
final class MemoryPictures with ChangeNotifier implements StagePictures {
  MemoryPictures({this.hasAll = false});

  /// Whether every picture is there, each with a name of its own.
  final bool hasAll;

  /// The pictures that are there, by their address.
  final Map<String, MemoryPicture> sizes = <String, MemoryPicture>{};
  final Set<String> broken = <String>{};

  /// What was asked for and is neither there nor broken.
  final Set<String> missing = <String>{};

  /// Lets a stage paint again after a change of [sizes] or [broken].
  void arrive(String address, double width, double height) {
    sizes[address] = MemoryPicture(width, height);
    missing.remove(address);
    notifyListeners();
  }

  @override
  Listenable get ready => this;
  @override
  bool get waiting => missing.isNotEmpty;

  @override
  StagePicture? of(String address) {
    if (address.isEmpty) return null;
    final MemoryPicture? found =
        sizes[address] ??
        (hasAll ? MemoryPicture(256, 256, name: address) : null);
    if (found == null && !broken.contains(address)) missing.add(address);
    return found;
  }

  @override
  bool failed(String address) => broken.contains(address);

  @override
  StagePicture pixels(
    String key,
    int width,
    int height,
    int Function(int x, int y) argb,
  ) => MemoryPicture(
    width.toDouble(),
    height.toDouble(),
    name: !hasAll
        ? null
        : 'pixels ${Object.hashAll(<int>[for (int y = 0; y < height; y++)
            for (int x = 0; x < width; x++) argb(x, y)])}',
  );

  @override
  StagePicture drawn(
    String key,
    double width,
    double height,
    void Function(Brush brush) paint,
  ) => MemoryPicture(width, height, name: hasAll ? key : null);
}

final class MemoryWorldPack with ChangeNotifier implements WorldPack {
  MemoryWorldPack([this._state = WorldPackState.ready]);

  WorldPackState _state;
  int loads = 0;

  @override
  WorldPackState get state => _state;
  set state(WorldPackState next) {
    _state = next;
    notifyListeners();
  }

  @override
  double progress = 0;

  @override
  WorldPackIndex? index;

  @override
  WorldModels models = WorldModels.none;

  @override
  Future<void> load() async => loads++;
}

/// No request of a test leaves the machine.
final class _NoWeb extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      http.StreamedResponse(const Stream<List<int>>.empty(), 404);
}

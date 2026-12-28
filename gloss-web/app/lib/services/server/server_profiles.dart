/// Paired servers and their tokens in browser storage. Pure Dart over a
/// [KeyValueStore]: localStorage and sessionStorage in the browser, a map in
/// tests.
library;

import 'dart:async';
import 'dart:convert';

import 'pairing.dart';

/// String storage: localStorage and sessionStorage in the browser, a map in
/// tests.
abstract class KeyValueStore {
  String? read(String key);

  /// Stores [value]. False when the browser refused it, so it lasts only as
  /// long as this page.
  bool write(String key, String value);

  void remove(String key);

  /// Keys another tab changed (null: everything may have changed).
  Stream<String?> get changes;
}

/// A token from `POST /v1/pair` (schema/editor/README.md, section 4).
class ServerToken {
  const ServerToken({
    required this.token,
    required this.tokenId,
    required this.scopes,
    required this.expiresAt,
    this.folders,
    this.lifetime,
    this.admin,
    this.counter = 0,
  });

  final String token;
  final String tokenId;
  final List<String> scopes;

  /// The folders the token reaches; null for every folder.
  final List<String>? folders;

  /// When the pairing ends unless used; each use moves it.
  final DateTime expiresAt;

  /// How long the pairing lasts after its last use.
  final Duration? lifetime;

  /// The UUID of the player who made the link; null for the console.
  final String? admin;

  /// The last accepted `X-Gloss-Counter`.
  final int counter;

  bool has(String scope) => scopes.contains(scope);

  ServerToken copyWith({
    DateTime? expiresAt,
    List<String>? scopes,
    int? counter,
  }) => ServerToken(
    token: token,
    tokenId: tokenId,
    scopes: scopes ?? this.scopes,
    expiresAt: expiresAt ?? this.expiresAt,
    folders: folders,
    lifetime: lifetime,
    admin: admin,
    counter: counter ?? this.counter,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'token': token,
    'tokenId': tokenId,
    'scopes': scopes,
    'folders': ?folders,
    'expiresAt': expiresAt.toUtc().toIso8601String(),
    if (lifetime != null) 'lifetimeSeconds': lifetime!.inSeconds,
    'admin': ?admin,
    'counter': counter,
  };

  static ServerToken? fromJson(Object? json) {
    if (json is! Map<String, Object?> ||
        json['token'] is! String ||
        json['tokenId'] is! String) {
      return null;
    }
    final DateTime? expires = DateTime.tryParse('${json['expiresAt']}');
    if (expires == null) return null;
    final Object? lifetime = json['lifetimeSeconds'];
    final Object? counter = json['counter'];
    return ServerToken(
      token: json['token']! as String,
      tokenId: json['tokenId']! as String,
      scopes: _strings(json['scopes']) ?? const <String>[],
      folders: _strings(json['folders']),
      expiresAt: expires.toUtc(),
      lifetime: lifetime is num ? Duration(seconds: lifetime.toInt()) : null,
      admin: json['admin'] is String ? json['admin']! as String : null,
      counter: counter is num ? counter.toInt() : 0,
    );
  }
}

List<String>? _strings(Object? json) => json is List<Object?>
    ? <String>[
        for (final Object? entry in json)
          if (entry is String) entry,
      ]
    : null;

/// A paired server: where to reach it and the pinned key. The token is kept
/// apart, in localStorage only when [remember] is set.
class ServerProfile {
  const ServerProfile({
    required this.fingerprint,
    required this.serverKey,
    required this.name,
    this.directUrl,
    this.relayUrl,
    this.label,
    this.client,
    this.remember = false,
    this.scopes = const <String>[],
    this.folders,
    this.documents,
    this.images,
  });

  final String fingerprint;
  final String serverKey;
  final String name;
  final String? directUrl;
  final String? relayUrl;

  /// The link name the pairing was made with (`label=`).
  final String? label;

  /// The name this browser was paired under.
  final String? client;
  final bool remember;

  /// What the pairing allows, kept past its end so that pairing again asks
  /// for the same. Empty in a list saved before it was kept.
  final List<String> scopes;

  /// The folders the pairing reaches; null for every folder.
  final List<String>? folders;

  /// The server's document and image counts at the last catalog read; null
  /// before the server was opened.
  final int? documents;
  final int? images;

  String get id => serverIdOf(fingerprint);

  ServerProfile copyWith({
    String? name,
    bool? remember,
    List<String>? scopes,
    List<String>? folders,
    int? documents,
    int? images,
  }) => ServerProfile(
    fingerprint: fingerprint,
    serverKey: serverKey,
    name: name ?? this.name,
    directUrl: directUrl,
    relayUrl: relayUrl,
    label: label,
    client: client,
    remember: remember ?? this.remember,
    scopes: scopes ?? this.scopes,
    folders: folders ?? this.folders,
    documents: documents ?? this.documents,
    images: images ?? this.images,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'fingerprint': fingerprint,
    'serverKey': serverKey,
    'name': name,
    'directUrl': ?directUrl,
    'relayUrl': ?relayUrl,
    'label': ?label,
    'client': ?client,
    'remember': remember,
    if (scopes.isNotEmpty) 'scopes': scopes,
    'folders': ?folders,
    'documents': ?documents,
    'images': ?images,
  };

  static ServerProfile? fromJson(Object? json) {
    if (json is! Map<String, Object?> ||
        json['fingerprint'] is! String ||
        json['serverKey'] is! String) {
      return null;
    }
    final String fingerprint = json['fingerprint']! as String;
    // The pin is the point: a stored profile whose key does not hash to its
    // fingerprint was tampered with and is dropped.
    try {
      if (!RegExp(r'^sha256:[0-9a-f]{64}$').hasMatch(fingerprint) ||
          fingerprintOf(json['serverKey']! as String) != fingerprint) {
        return null;
      }
    } on FormatException {
      return null;
    }
    final Object? documents = json['documents'];
    final Object? images = json['images'];
    return ServerProfile(
      fingerprint: fingerprint,
      serverKey: json['serverKey']! as String,
      name: json['name'] is String
          ? json['name']! as String
          : serverIdOf(fingerprint),
      directUrl: json['directUrl'] as String?,
      relayUrl: json['relayUrl'] as String?,
      label: json['label'] as String?,
      client: json['client'] as String?,
      remember: json['remember'] == true,
      scopes: _strings(json['scopes']) ?? const <String>[],
      folders: _strings(json['folders']),
      documents: documents is num ? documents.toInt() : null,
      images: images is num ? images.toInt() : null,
    );
  }
}

/// A server this browser forgot, with the token that still has to end on the
/// server. Null when it held none.
class ForgottenServer {
  const ForgottenServer(this.profile, this.token);

  final ServerProfile profile;
  final ServerToken? token;

  Map<String, Object?> toJson() => <String, Object?>{
    'server': profile.toJson(),
    'token': ?token?.toJson(),
  };

  static ForgottenServer? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final ServerProfile? profile = ServerProfile.fromJson(json['server']);
    return profile == null
        ? null
        : ForgottenServer(profile, ServerToken.fromJson(json['token']));
  }
}

/// Saved servers in localStorage; each token in localStorage when the user
/// asked to be remembered, otherwise in sessionStorage for this tab.
class ServerProfileStore {
  ServerProfileStore({required this.local, required this.session});

  final KeyValueStore local;
  final KeyValueStore session;

  static const String profilesKey = 'gloss.servers';
  static const String forgottenKey = 'gloss.forgotten';
  static String tokenKey(String serverId) => 'gloss.token.$serverId';

  /// What the last tab to learn it found: the server online or not
  /// reachable. Every tab reads it, so all of them say the same word.
  static String reachKey(String serverId) => 'gloss.reach.$serverId';
  static const String _reachPrefix = 'gloss.reach.';

  List<ServerProfile> load() {
    final String? text = local.read(profilesKey);
    if (text == null) return const <ServerProfile>[];
    try {
      final Object? json = jsonDecode(text);
      if (json is! List<Object?>) return const <ServerProfile>[];
      return <ServerProfile>[
        for (final Object? entry in json)
          if (ServerProfile.fromJson(entry) case final ServerProfile profile)
            profile,
      ];
    } on FormatException {
      return const <ServerProfile>[];
    }
  }

  /// Whether a list is stored that nobody can read.
  bool get unreadable {
    final String? text = local.read(profilesKey);
    if (text == null) return false;
    try {
      return jsonDecode(text) is! List<Object?>;
    } on FormatException {
      return true;
    }
  }

  /// Throws away the stored list, and answers what it was for [putBack].
  String? removeList() {
    final String? text = local.read(profilesKey);
    local.remove(profilesKey);
    return text;
  }

  void putBack(String list) => local.write(profilesKey, list);

  /// False when the browser refused to store the list.
  bool save(List<ServerProfile> profiles) => local.write(
    profilesKey,
    jsonEncode(<Map<String, Object?>>[
      for (final ServerProfile profile in profiles) profile.toJson(),
    ]),
  );

  /// Another tab changed the saved servers.
  Stream<void> get changes =>
      local.changes.where((String? key) => key == null || key == profilesKey);

  /// Another tab changed a server's token (paired again, or forgot it).
  Stream<String?> get tokenChanges => local.changes.where(
    (String? key) => key == null || key.startsWith('gloss.token.'),
  );

  /// Another tab learned whether a server is online: its id.
  Stream<String> get reachChanges => local.changes
      .where((String? key) => key != null && key.startsWith(_reachPrefix))
      .map((String? key) => key!.substring(_reachPrefix.length));

  /// Whether [serverId] was last found online; null when no tab said.
  bool? reach(String serverId) {
    final String? text = local.read(reachKey(serverId));
    if (text == null) return null;
    try {
      final Object? json = jsonDecode(text);
      return json is Map<String, Object?> && json['online'] is bool
          ? json['online']! as bool
          : null;
    } on FormatException {
      return null;
    }
  }

  /// Tells every tab whether [serverId] answers; [at] makes each report a
  /// change other tabs hear.
  void saveReach(
    String serverId, {
    required bool online,
    required DateTime at,
  }) => local.write(
    reachKey(serverId),
    jsonEncode(<String, Object?>{
      'online': online,
      'at': at.millisecondsSinceEpoch,
    }),
  );

  ServerToken? token(ServerProfile profile) =>
      (profile.remember ? _token(local, profile) : null) ??
      _token(session, profile);

  static ServerToken? _token(KeyValueStore store, ServerProfile profile) {
    final String? text = store.read(tokenKey(profile.id));
    if (text == null) return null;
    try {
      return ServerToken.fromJson(jsonDecode(text));
    } on FormatException {
      return null;
    }
  }

  /// False when the browser refused to keep the token as asked. A remembered
  /// one it does not take then lasts as long as this tab.
  bool saveToken(ServerProfile profile, ServerToken token) {
    final String key = tokenKey(profile.id);
    final String text = jsonEncode(token.toJson());
    if (profile.remember && local.write(key, text)) {
      session.remove(key);
      return true;
    }
    local.remove(key);
    return session.write(key, text) && !profile.remember;
  }

  /// Removes the token of [profile], or only the one named [tokenId].
  void forgetToken(ServerProfile profile, [String? tokenId]) {
    for (final KeyValueStore store in <KeyValueStore>[session, local]) {
      if (tokenId == null || _token(store, profile)?.tokenId == tokenId) {
        store.remove(tokenKey(profile.id));
      }
    }
  }

  /// The forgotten servers whose pairing has not ended yet.
  List<ForgottenServer> forgotten() => <ForgottenServer>[
    ..._forgotten(local),
    ..._forgotten(session),
  ];

  static List<ForgottenServer> _forgotten(KeyValueStore store) {
    final String? text = store.read(forgottenKey);
    if (text == null) return const <ForgottenServer>[];
    try {
      final Object? json = jsonDecode(text);
      return <ForgottenServer>[
        if (json is List<Object?>)
          for (final Object? entry in json)
            if (ForgottenServer.fromJson(entry) case final ForgottenServer gone)
              gone,
      ];
    } on FormatException {
      return const <ForgottenServer>[];
    }
  }

  /// Keeps [gone] until its pairing has ended, where its token was kept.
  void keepForgotten(ForgottenServer gone) => _writeForgotten(gone, keep: true);

  void dropForgotten(ForgottenServer gone) =>
      _writeForgotten(gone, keep: false);

  void _writeForgotten(ForgottenServer gone, {required bool keep}) {
    final KeyValueStore store = gone.profile.remember ? local : session;
    final List<Map<String, Object?>> entries = <Map<String, Object?>>[
      for (final ForgottenServer other in _forgotten(store))
        if (other.profile.id != gone.profile.id ||
            other.token?.tokenId != gone.token?.tokenId)
          other.toJson(),
      if (keep) gone.toJson(),
    ];
    if (entries.isEmpty) {
      store.remove(forgottenKey);
    } else {
      store.write(forgottenKey, jsonEncode(entries));
    }
  }
}

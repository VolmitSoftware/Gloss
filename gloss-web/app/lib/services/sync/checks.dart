part of '../editor_sync.dart';

/// The revision grammar shared with the relay and the plugin: a lowercase
/// SHA-256 with its algorithm prefix.
final RegExp editorSyncRevisionPattern = RegExp(r'^sha256:[0-9a-f]{64}$');

final RegExp editorSyncKindPattern = RegExp(r'^[a-z][a-z0-9-]{0,31}$');

final RegExp _uuidPattern = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);
final RegExp _worldKeyPattern = RegExp(r'^[a-z0-9._-]+:[a-z0-9/._-]+$');
final RegExp _permissionPattern = RegExp(r'^[a-z0-9][a-z0-9._-]*$');

Map<String, dynamic> _copyStringMap(Map raw) => <String, dynamic>{
  for (final MapEntry<Object?, Object?> entry in raw.entries)
    if (entry.key is String) entry.key! as String: entry.value,
};

String _canonicalJson(Object? value) {
  if (value is num) {
    return _canonicalNumber(value);
  }
  if (value == null || value is bool || value is String) {
    return jsonEncode(value);
  }
  if (value is List) {
    return '[${value.map(_canonicalJson).join(',')}]';
  }
  if (value is Map) {
    final List<String> keys = <String>[
      for (final Object? key in value.keys)
        if (key is String) key,
    ]..sort();
    if (keys.length != value.length) {
      throw const FormatException(
        'Canonical JSON object keys must be strings.',
      );
    }
    return '{${keys.map((String key) => '${jsonEncode(key)}:${_canonicalJson(value[key])}').join(',')}}';
  }
  throw const FormatException('Canonical JSON contains an unsupported value.');
}

String _canonicalNumber(num value) {
  final double numeric = value.toDouble();
  if (!numeric.isFinite) {
    throw const FormatException('Canonical JSON numbers must be finite.');
  }
  if (numeric == 0) return '0';
  final String encoded = numeric.toString();
  if (encoded.endsWith('.0')) {
    return encoded.substring(0, encoded.length - 2);
  }
  return encoded.replaceFirstMapped(
    RegExp(r'e([+-]?)0+(\d+)'),
    (Match match) => 'e${match.group(1)}${match.group(2)}',
  );
}

void _validatePanelDefinition(Map<String, dynamic> board, Set<String> menuIds) {
  _requireExactKeys(
    <String, dynamic>{'show': true, ...board},
    const <String>{
      'schemaVersion',
      'id',
      'uuid',
      'revision',
      'rootMenuId',
      'transform',
      'follow',
      'visibility',
      'show',
    },
  );
  final Object? show = board['show'];
  if (show != null &&
      show is! bool &&
      (show is! String || show.trim().isEmpty)) {
    throw const FormatException('show must be a boolean or expression.');
  }
  final List<HuiIssue> showIssues = validateGlossShow(show);
  if (showIssues.isNotEmpty) {
    throw FormatException(showIssues.first.message);
  }
  final Object? schemaVersion = board['schemaVersion'];
  final Object? id = board['id'];
  final Object? uuid = board['uuid'];
  final Object? revision = board['revision'];
  final Object? rootMenuId = board['rootMenuId'];
  if (schemaVersion != 1 ||
      id is! String ||
      !isCanonicalMenuId(id) ||
      id != id.toLowerCase() ||
      uuid is! String ||
      !_uuidPattern.hasMatch(uuid) ||
      revision is! num ||
      !revision.isFinite ||
      revision.toInt() != revision ||
      revision.toInt() < 1 ||
      revision.toInt() > huiEditorSyncMaxSafeInteger ||
      rootMenuId is! String ||
      !menuIds.contains(rootMenuId)) {
    throw const FormatException('The world panel identity is invalid.');
  }
  _validateBoardTransform(board['transform']);
  _validateBoardFollow(board['follow']);
  _validateBoardVisibility(board['visibility']);
}

void _validateBoardTransform(Object? raw) {
  final Map<String, dynamic> transform = _strictStringMap(
    raw,
    'world panel transform',
  );
  _requireExactKeys(transform, const <String>{
    'worldKey',
    'worldUuid',
    'x',
    'y',
    'z',
    'yaw',
    'pitch',
    'roll',
    'scale',
  });
  final Object? worldKey = transform['worldKey'];
  final Object? worldUuid = transform['worldUuid'];
  if (worldKey is! String ||
      worldKey.length > 255 ||
      !_worldKeyPattern.hasMatch(worldKey) ||
      worldUuid is! String ||
      !_uuidPattern.hasMatch(worldUuid)) {
    throw const FormatException('The world panel transform is invalid.');
  }
  for (final String field in <String>[
    'x',
    'y',
    'z',
    'yaw',
    'pitch',
    'roll',
    'scale',
  ]) {
    final Object? value = transform[field];
    if (value is! num || !value.isFinite) {
      throw const FormatException('The world panel transform is invalid.');
    }
  }
  final num scale = transform['scale']! as num;
  if (scale < 0.05 || scale > 16) {
    throw const FormatException('The world panel scale is invalid.');
  }
}

void _validateBoardFollow(Object? raw) {
  final Map<String, dynamic> follow = _strictStringMap(
    raw,
    'world panel follow settings',
  );
  _requireExactKeys(follow, const <String>{
    'mode',
    'targetPlayerUuid',
    'rotation',
  });
  final Object? mode = follow['mode'];
  final Object? target = follow['targetPlayerUuid'];
  final Object? rotation = follow['rotation'];
  if (mode == 'none') {
    if (target != null || rotation != 'fixed') {
      throw const FormatException(
        'The world panel follow settings are invalid.',
      );
    }
    return;
  }
  if (mode != 'player' ||
      target is! String ||
      !_uuidPattern.hasMatch(target) ||
      !const <String>{'fixed', 'yaw', 'full'}.contains(rotation)) {
    throw const FormatException('The world panel follow settings are invalid.');
  }
}

void _validateBoardVisibility(Object? raw) {
  final Map<String, dynamic> visibility = _strictStringMap(
    raw,
    'world panel visibility',
  );
  _requireExactKeys(visibility, const <String>{
    'mode',
    'viewPermission',
    'interactPermission',
    'viewRange',
    'interactionRange',
  });
  final Object? mode = visibility['mode'];
  final Object? viewPermission = visibility['viewPermission'];
  final Object? interactPermission = visibility['interactPermission'];
  final Object? viewRange = visibility['viewRange'];
  final Object? interactionRange = visibility['interactionRange'];
  if (!const <String>{'public', 'permission', 'hidden'}.contains(mode) ||
      !_validPermission(viewPermission) ||
      !_validPermission(interactPermission) ||
      viewRange is! num ||
      !viewRange.isFinite ||
      viewRange <= 0 ||
      viewRange > 256 ||
      interactionRange is! num ||
      !interactionRange.isFinite ||
      interactionRange <= 0 ||
      interactionRange > 32 ||
      interactionRange > viewRange ||
      (mode == 'permission' && viewPermission == null) ||
      (mode != 'permission' && viewPermission != null) ||
      (mode == 'hidden' && interactPermission != null)) {
    throw const FormatException('The world panel visibility is invalid.');
  }
}

Map<String, dynamic> _strictStringMap(Object? raw, String label) {
  if (raw is! Map) throw FormatException(_invalidMapMessage(label));
  final Map<String, dynamic> result = _copyStringMap(raw);
  if (result.length != raw.length) {
    throw FormatException(_invalidMapMessage(label));
  }
  return result;
}

String _invalidMapMessage(String label) => switch (label) {
  'world panel transform' => huiText('Invalid world panel transform.'),
  'world panel follow settings' => huiText(
    'Invalid world panel follow settings.',
  ),
  'world panel visibility' => huiText('Invalid world panel visibility.'),
  _ => throw ArgumentError.value(label, 'label'),
};

void _requireExactKeys(Map<String, dynamic> value, Set<String> keys) {
  if (value.length != keys.length || !value.keys.toSet().containsAll(keys)) {
    throw const FormatException(
      'World panel definitions cannot contain unsupported fields.',
    );
  }
}

bool _validPermission(Object? value) =>
    value == null || (value is String && _permissionPattern.hasMatch(value));

bool _validSyncImagePath(String path) {
  if (validateImagePath(path) != null || path != path.trim()) return false;
  for (final String segment in path.split('/')) {
    if (segment == '.' || segment == '..' || segment.startsWith('.')) {
      return false;
    }
  }
  return true;
}

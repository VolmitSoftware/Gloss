part of '../gloss_text.dart';

final class GlossTextExpressionSamples {
  const GlossTextExpressionSamples({
    this.placeholders = _defaultExpressionPlaceholders,
    this.metrics = _defaultExpressionMetrics,
    this.serverTps = 19.8,
    this.names = const GlossNamesCatalog(),
    this.glyphs = const GlyphFunctions(),
    this.strings = GlossStrings.none,
    this.bedrockViewer = false,
    this.values = const <String, Object>{},
  });

  final Map<String, Object> placeholders;
  final Map<String, double> metrics;
  final double serverTps;
  final GlossNamesCatalog names;
  final GlyphFunctions glyphs;
  final GlossStrings strings;

  /// What `player.bedrock` answers for the sampled viewer. The browser has no
  /// Geyser to ask, so the simulated viewer is a Java client unless a surface
  /// says otherwise.
  final bool bedrockViewer;

  final Map<String, Object> values;
}

const Map<String, Object> _defaultExpressionPlaceholders = <String, Object>{
  'player_name': 'Builder',
  'player_ping': 42.0,
  'player_health': 18.0,
  'player_level': 27.0,
  'server_online': 86.0,
  'server_max_players': 250.0,
  'server_tps_1': 19.8,
};

const Map<String, double> _defaultExpressionMetrics = <String, double>{
  'react.tps': 19.8,
  'react.tick-ms': 12.4,
  'gloss.boards-active': 7.0,
};

String _applyTextExpressions(
  String input,
  int nowMs,
  GlossTextExpressionSamples samples,
  List<String> used,
  List<String> errors, {
  String Function(String)? literalEncoder,
  bool viewerAware = true,
}) {
  if (!input.contains('{{')) return input;
  final StringBuffer output = StringBuffer();
  int cursor = 0;
  int open = input.indexOf('{{');
  bool replaced = false;
  final GlossTextExpressionScope scope = GlossTextExpressionScope(
    nowMs,
    samples,
    viewerAware: viewerAware,
  );
  while (open >= 0) {
    final int close = input.indexOf('}}', open + 2);
    if (close < 0) break;
    final String source = input.substring(open + 2, close).trim();
    if (source.isEmpty || source.length > 1024) {
      open = input.indexOf('{{', close + 2);
      continue;
    }
    try {
      final String value = evalString(parsePreviewExpr(source), scope);
      output
        ..write(input.substring(cursor, open))
        ..write(literalEncoder == null ? value : literalEncoder(value));
      used.add(source);
      replaced = true;
      cursor = close + 2;
    } on PExprException catch (failure) {
      errors.add(
        huiText('{message} at {position}', <String, Object?>{
          'message': failure.message,
          'position': failure.position,
        }),
      );
    }
    open = input.indexOf('{{', close + 2);
  }
  if (!replaced) return input;
  output.write(input.substring(cursor));
  return output.toString();
}

final class GlossTextExpressionScope extends PExprScope {
  GlossTextExpressionScope(this.nowMs, this.samples, {this.viewerAware = true});

  final int nowMs;
  final GlossTextExpressionSamples samples;
  final bool viewerAware;

  @override
  Object? variable(String dottedName) {
    final Object? supplied = samples.values[dottedName];
    if (supplied != null) return supplied;
    final String? readable = _nameVariable(dottedName);
    if (readable != null) return readable;
    switch (dottedName) {
      case 'time.ms':
        return nowMs.toDouble();
      case 'time.seconds':
        return nowMs / 1000.0;
      case 'time.ticks':
        return nowMs / 50.0;
      case 'player.name':
      case 'player.displayName':
      case 'player.username':
        return viewerAware ? samples.placeholders['player_name'] : null;
      case 'player.ping':
        return viewerAware ? _sampleNumber('player_ping') : null;
      case 'player.health':
        return viewerAware ? _sampleNumber('player_health') : null;
      case 'player.level':
        return viewerAware ? _sampleNumber('player_level') : null;
      case 'player.bedrock':
        return viewerAware ? samples.bedrockViewer : null;
      case 'server.online':
        return _sampleNumber('server_online');
      case 'server.maxPlayers':
        return _sampleNumber('server_max_players');
      case 'server.tps':
        return samples.serverTps;
      case 'pack.loaded':
        return samples.glyphs.loaded;
      default:
        return samples.metrics[dottedName];
    }
  }

  String? _nameVariable(String key) {
    if (key == 'world.displayName') {
      return samples.names.name(
        GlossNameCategory.worlds,
        '${samples.values['world.name'] ?? 'world'}',
      );
    }
    if (key == 'world.environmentName' || key.endsWith('.dimensionName')) {
      return samples.names.name(
        GlossNameCategory.dimensions,
        '${samples.values['world.environment'] ?? 'overworld'}',
      );
    }
    for (final (String suffix, GlossNameCategory category, String fallback)
        in <(String, GlossNameCategory, String)>[
          ('.worldName', GlossNameCategory.worlds, 'world'),
          ('.gameModeName', GlossNameCategory.gameModes, 'survival'),
          ('.groupName', GlossNameCategory.groups, ''),
          ('.typeName', GlossNameCategory.entities, 'player'),
          ('.materialName', GlossNameCategory.materials, ''),
          ('.causeName', GlossNameCategory.damageCauses, ''),
          ('.directSourceTypeName', GlossNameCategory.entities, ''),
        ]) {
      if (!key.endsWith(suffix)) continue;
      if (!viewerAware &&
          (key.startsWith('player.') || key.startsWith('viewer.'))) {
        return null;
      }
      final String rawKey = key.substring(0, key.length - 4);
      return samples.names.name(
        category,
        '${samples.values[rawKey] ?? fallback}',
      );
    }
    return null;
  }

  @override
  Object? call(String name, List<Object?> args) {
    switch (name) {
      case 'name':
        if (args.length != 2 || args[0] is! String || args[1] is! String) {
          return null;
        }
        for (final GlossNameCategory category in GlossNameCategory.values) {
          if (category.name == args[0]) {
            return samples.names.name(category, args[1]! as String);
          }
        }
        return null;
      case 'lang':
        if (args.isEmpty) {
          throw const PExprException(
            'lang expects at least 1 argument (the message key), got 0',
            previewNoPosition,
          );
        }
        final Object? key = args.first;
        if (key is! String) {
          throw const PExprException(
            'lang argument 1 (key) must be a string',
            previewNoPosition,
          );
        }
        return samples.strings.text(key, args.sublist(1));
      case 'papi':
        return _papi(args, false);
      case 'papiNumber':
        return _papi(args, true);
      case 'metric':
        if ((args.length != 1 && args.length != 2) || args.first is! String) {
          throw const PExprException(
            'metric expects a key and optional numeric fallback',
            previewNoPosition,
          );
        }
        final Object? fallback = args.length == 2 ? args[1] : null;
        if (fallback != null && fallback is! double) {
          throw const PExprException(
            'metric fallback must be a number',
            previewNoPosition,
          );
        }
        final double? value = samples.metrics[args.first as String];
        if (value != null) return value;
        if (fallback != null) return fallback;
        throw PExprException(
          'unknown metric: {key}',
          previewNoPosition,
          <String, Object?>{'key': args.first as String},
        );
      default:
        return samples.glyphs(name, args) ?? previewStdFunction(name, args);
    }
  }

  Object _papi(List<Object?> args, bool numeric) {
    if ((args.length != 1 && args.length != 2) || args.first is! String) {
      if (numeric) {
        throw const PExprException(
          'papiNumber expects a key and optional fallback',
          previewNoPosition,
        );
      }
      throw const PExprException(
        'papi expects a key and optional fallback',
        previewNoPosition,
      );
    }
    final Object? fallback = args.length == 2 ? args[1] : null;
    if (numeric && fallback != null && fallback is! double) {
      throw const PExprException(
        'papiNumber fallback must be a number',
        previewNoPosition,
      );
    }
    if (!numeric && fallback != null && fallback is! String) {
      throw const PExprException(
        'papi fallback must be a string',
        previewNoPosition,
      );
    }
    final String raw = args.first as String;
    final String key = raw.startsWith('%') && raw.endsWith('%')
        ? raw.substring(1, raw.length - 1)
        : raw;
    final Object? value = viewerAware
        ? samples.placeholders[key]
        : _viewerlessNativeValue(key);
    if (value == null) {
      if (fallback != null) return fallback;
      if (numeric) {
        if (viewerAware) {
          return previewStdFunction('number', <Object?>['%$key%'])!;
        }
        throw const PExprException(
          'papiNumber requires a player-backed surface',
          previewNoPosition,
        );
      }
      return '%$key%';
    }
    if (!numeric) return previewStringify(value);
    try {
      return previewStdFunction('number', <Object?>[value])!;
    } on PExprException {
      if (fallback != null) return fallback;
      rethrow;
    }
  }

  Object? _viewerlessNativeValue(String key) => switch (key) {
    'server_online' => variable('server.online'),
    'server_max_players' => variable('server.maxPlayers'),
    'server_tps' => variable('server.tps'),
    _ => null,
  };

  double? _sampleNumber(String key) {
    final Object? value = samples.placeholders[key];
    return value is double ? value : null;
  }
}

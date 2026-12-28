import 'json_codec.dart';

final class BehaviorStateDeclaration {
  BehaviorStateDeclaration({
    required this.scope,
    required this.type,
    this.defaultValue,
    this.hasDefault = false,
    Map<String, Object?>? extras,
  }) : extras = extras ?? <String, Object?>{};
  String scope;
  String type;
  Object? defaultValue;
  bool hasDefault;
  final Map<String, Object?> extras;

  static BehaviorStateDeclaration? read(Object? raw) {
    if (raw is! Map || raw['scope'] is! String || raw['type'] is! String) {
      return null;
    }
    return BehaviorStateDeclaration(
      scope: raw['scope'] as String,
      type: raw['type'] as String,
      defaultValue: huiDeepCopy(raw['default']),
      hasDefault: raw.containsKey('default'),
      extras: <String, Object?>{
        for (final MapEntry<Object?, Object?> field in raw.entries)
          if (field.key is String &&
              !const <String>{'scope', 'type', 'default'}.contains(field.key))
            field.key! as String: huiDeepCopy(field.value),
      },
    );
  }

  Object? get resolvedDefault {
    final Object? value = defaultValue;
    if (value == null) {
      return switch (type) {
        'number' => 0,
        'boolean' => false,
        _ => '',
      };
    }
    return switch (type) {
      'number' =>
        value is num
            ? value
            : value is bool
            ? (value ? 1 : 0)
            : double.tryParse('$value'.trim()),
      'boolean' =>
        value is bool
            ? value
            : value is num
            ? value != 0
            : switch ('$value'.trim().toLowerCase()) {
                'true' || 'yes' || 'on' || '1' => true,
                'false' || 'no' || 'off' || '0' => false,
                _ => null,
              },
      'string' => '$value',
      _ => null,
    };
  }

  Map<String, Object?> toJson() => <String, Object?>{
    ...extras,
    'scope': scope,
    'type': type,
    if (hasDefault) 'default': huiDeepCopy(defaultValue),
  };
}

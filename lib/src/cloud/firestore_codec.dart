/// Converts plain Dart values to and from Firestore REST "Value" JSON.
library;

Map<String, dynamic> encodeValue(Object? v) {
  if (v == null) return {'nullValue': null};
  if (v is bool) return {'booleanValue': v};
  if (v is int) return {'integerValue': v.toString()};
  if (v is double) {
    if (!v.isFinite) throw ArgumentError.value(v, 'value', 'Must be finite');
    return {'doubleValue': v};
  }
  if (v is String) return {'stringValue': v};
  if (v is DateTime) return {'timestampValue': v.toUtc().toIso8601String()};
  if (v is Map<String, Object?>) {
    return {
      'mapValue': {'fields': encodeFields(v)},
    };
  }
  if (v is Iterable<Object?>) {
    return {
      'arrayValue': {'values': v.map(encodeValue).toList()},
    };
  }
  throw ArgumentError('Unsupported Firestore value: ${v.runtimeType}');
}

Map<String, dynamic> encodeFields(Map<String, Object?> data) =>
    {for (final e in data.entries) e.key: encodeValue(e.value)};

Object? decodeValue(Map<String, dynamic> v) {
  if (v.containsKey('nullValue')) return null;
  if (v.containsKey('booleanValue')) return v['booleanValue'] as bool;
  if (v.containsKey('integerValue')) {
    return int.tryParse('${v['integerValue']}') ?? 0;
  }
  if (v.containsKey('doubleValue')) return (v['doubleValue'] as num).toDouble();
  if (v.containsKey('stringValue')) return v['stringValue'] as String;
  if (v.containsKey('timestampValue')) {
    return DateTime.tryParse(v['timestampValue'] as String);
  }
  if (v.containsKey('mapValue')) {
    final fields = (v['mapValue'] as Map<String, dynamic>)['fields'];
    return fields == null ? <String, Object?>{} : decodeFields(fields as Map<String, dynamic>);
  }
  if (v.containsKey('arrayValue')) {
    final values = (v['arrayValue'] as Map<String, dynamic>)['values'];
    if (values == null) return <Object?>[];
    return [
      for (final x in values as List<dynamic>) decodeValue(x as Map<String, dynamic>),
    ];
  }
  return null;
}

Map<String, Object?> decodeFields(Map<String, dynamic> fields) => {
      for (final e in fields.entries)
        e.key: decodeValue(e.value as Map<String, dynamic>),
    };

/// Reads a number from a decoded document (int or double).
double numOf(Map<String, Object?> d, String key, [double fallback = 0]) {
  final v = d[key];
  return v is num ? v.toDouble() : fallback;
}

String strOf(Map<String, Object?> d, String key, [String fallback = '']) {
  final v = d[key];
  return v is String ? v : fallback;
}

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models/field_config.dart';
import 'ui/strings.dart';

/// Device-local preferences: language and the last field set up.
class AppSettings extends ChangeNotifier {
  static const _kLang = 'app.lang';
  static const _kField = 'app.lastField';
  static const _kFieldName = 'app.lastFieldName';

  SharedPreferences? _prefs;
  AppLang lang = AppLang.en;
  FieldConfig? lastConfig;
  String lastFieldName = 'Field 1';

  Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (_) {
      return; // storage unavailable: keep defaults
    }
    final p = _prefs!;
    final code = p.getString(_kLang);
    lang = AppLang.values.firstWhere((l) => l.name == code, orElse: () => AppLang.en);
    lastFieldName = p.getString(_kFieldName) ?? lastFieldName;
    final raw = p.getString(_kField);
    if (raw != null) {
      try {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        double v(String k) => (m[k] as num).toDouble();
        final c = FieldConfig(
          length: v('length'),
          width: v('width'),
          implementWidth: v('implementWidth'),
          headland: v('headland'),
          overlapPercent: v('overlapPercent'),
          minTurnRadius: v('minTurnRadius'),
        );
        if (c.validate().isEmpty) lastConfig = c;
      } catch (_) {
        // Ignore a corrupt saved field.
      }
    }
  }

  Future<void> setLang(AppLang l) async {
    lang = l;
    notifyListeners();
    await _prefs?.setString(_kLang, l.name);
  }

  Future<void> rememberField(String name, FieldConfig c) async {
    lastConfig = c;
    lastFieldName = name;
    await _prefs?.setString(_kFieldName, name);
    await _prefs?.setString(
      _kField,
      jsonEncode({
        'length': c.length,
        'width': c.width,
        'implementWidth': c.implementWidth,
        'headland': c.headland,
        'overlapPercent': c.overlapPercent,
        'minTurnRadius': c.minTurnRadius,
      }),
    );
  }
}

/// App-wide instance.
final AppSettings settings = AppSettings();

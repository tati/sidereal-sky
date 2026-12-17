import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'models/birth_city.dart';
import 'models/chart_result.dart';

/// What someone entered on the birth chart form. Stored only on the device.
class BirthInfo {
  final int year, month, day;

  /// Null when the person doesn't know their birth time.
  final int? hour, minute;

  /// Null only for charts saved before birth city existed.
  final BirthCity? city;

  const BirthInfo({
    required this.year,
    required this.month,
    required this.day,
    this.hour,
    this.minute,
    this.city,
  });

  bool get timeKnown => hour != null && minute != null;

  /// A complete chart needs a city.
  bool get isComplete => city != null;

  /// The birth date (and time, if known) as plain wall-clock values. This is
  /// not a moment in time until it's combined with the city's time zone.
  DateTime get localDate => DateTime(year, month, day, hour ?? 0, minute ?? 0);

  Map<String, dynamic> toJson() => {
        'y': year,
        'm': month,
        'd': day,
        if (hour != null) 'h': hour,
        if (minute != null) 'min': minute,
        if (city != null) 'city': city!.toJson(),
      };

  factory BirthInfo.fromJson(Map<String, dynamic> j) => BirthInfo(
        year: j['y'] as int,
        month: j['m'] as int,
        day: j['d'] as int,
        hour: j['h'] as int?,
        minute: j['min'] as int?,
        city: j['city'] == null ? null : BirthCity.fromJson(j['city'] as Map<String, dynamic>),
      );

  /// Identifies these exact inputs, so a saved chart is only reused for them.
  String get fingerprint => jsonEncode(toJson());

  @override
  bool operator ==(Object other) => other is BirthInfo && other.fingerprint == fingerprint;

  @override
  int get hashCode => fingerprint.hashCode;
}

class BirthInfoService {
  static const _keyInfo = 'birth_info_v3';
  static const _keyChart = 'birth_chart_cache_v4'; // v4: equinox-of-date fix

  // Keys from before birth city existed (date + time only, no time zone).
  static const _legacyKeys = [
    'birth_datetime',
    'birth_location',
    'birth_chart_cache',
    'birth_chart_cache_v2',
    'birth_chart_cache_v3',
  ];

  static Future<void> save(BirthInfo info) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyInfo, info.fingerprint);
    await prefs.remove(_keyChart);
    for (final k in _legacyKeys) {
      await prefs.remove(k);
    }
  }

  /// The saved birth details. Details saved by an older version come back with
  /// no city, so the form can ask for just that.
  static Future<BirthInfo?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyInfo);
    if (raw != null) {
      try {
        return BirthInfo.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        return null;
      }
    }
    final legacy = prefs.getString('birth_datetime');
    if (legacy == null) return null;
    final dt = DateTime.tryParse(legacy);
    if (dt == null) return null;
    return BirthInfo(year: dt.year, month: dt.month, day: dt.day, hour: dt.hour, minute: dt.minute);
  }

  /// Saves a finished chart, tied to the inputs it was calculated from.
  static Future<void> saveChart(BirthInfo info, ChartResult chart) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyChart, jsonEncode({'for': info.fingerprint, 'chart': chart.toJson()}));
  }

  /// The saved chart for [info], if there is one. With no [info], returns any
  /// saved chart (used to label the "My Chart" button).
  static Future<ChartResult?> loadChart([BirthInfo? info]) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyChart);
    if (raw == null) return null;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      if (info != null && j['for'] != info.fingerprint) return null;
      return ChartResult.fromJson(j['chart'] as Map<String, dynamic>);
    } catch (_) {
      await prefs.remove(_keyChart);
      return null;
    }
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyInfo);
    await prefs.remove(_keyChart);
    for (final k in _legacyKeys) {
      await prefs.remove(k);
    }
  }
}

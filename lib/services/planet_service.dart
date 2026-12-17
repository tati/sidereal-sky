import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/astro_utils.dart';
import 'astro_service.dart';

/// NASA JPL Horizons body IDs for the planets beyond the Sun and Moon,
/// in traditional order.
const Map<String, String> planetCommands = {
  'Mercury': '199',
  'Venus': '299',
  'Mars': '499',
  'Jupiter': '599',
  'Saturn': '699',
  'Uranus': '799',
  'Neptune': '899',
  'Pluto': '999',
};

const Map<String, String> planetSymbols = {
  'Sun': '☉', 'Moon': '☽', 'Mercury': '☿', 'Venus': '♀', 'Mars': '♂',
  'Jupiter': '♃', 'Saturn': '♄', 'Uranus': '♅', 'Neptune': '♆', 'Pluto': '♇',
};

class PlanetService {
  static const _cacheKey = 'daily_planets_v2'; // v2: equinox-of-date fix

  /// The local calendar day a cache entry belongs to, e.g. "2026-11-30".
  static String dayKey(DateTime localNow) =>
      '${localNow.year.toString().padLeft(4, '0')}-'
      '${localNow.month.toString().padLeft(2, '0')}-'
      '${localNow.day.toString().padLeft(2, '0')}';

  /// Today's sidereal planet longitudes, if they were already saved today.
  ///
  /// Planets other than the Moon move at most a degree or two a day, so one
  /// lookup per day is plenty and keeps NASA requests to a minimum.
  static Future<Map<String, double>?> loadToday(DateTime localNow) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey);
      if (raw == null) return null;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      if (decoded['day'] != dayKey(localNow)) return null;
      final lons = (decoded['lons'] as Map<String, dynamic>)
          .map((k, v) => MapEntry(k, (v as num).toDouble()));
      if (!planetCommands.keys.every(lons.containsKey)) return null;
      return lons;
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveToday(DateTime localNow, Map<String, double> lons) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cacheKey, jsonEncode({'day': dayKey(localNow), 'lons': lons}));
  }

  /// Fetches one planet's sidereal longitude at [utc], or null if NASA
  /// couldn't be reached or returned something unusable.
  static Future<double?> fetchSiderealLongitude(String command, DateTime utc) async {
    String fmt(DateTime d) => '${d.toUtc().toIso8601String().split('.').first}Z';
    final raw = await AstroService.fetchAstroData(
      startDate: fmt(utc.subtract(const Duration(minutes: 1))),
      endDate: fmt(utc.add(const Duration(minutes: 1))),
      stepSize: '1m',
      command: command,
    );
    final data = AstroService.parseAstroData(raw);
    if (data.isEmpty) return null;
    return adjustToSidereal(data.first.longitude, calculateLahiriAyanamsa(utc));
  }
}

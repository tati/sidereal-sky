import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'models/birth_city.dart';

/// One type-ahead suggestion, e.g. title "Barcelona", subtitle "Spain".
class CitySuggestion {
  final String title;
  final String subtitle;
  const CitySuggestion(this.title, this.subtitle);

  @override
  bool operator ==(Object other) => other is CitySuggestion && other.title == title && other.subtitle == subtitle;

  @override
  int get hashCode => Object.hash(title, subtitle);
}

class CitySearchException implements Exception {
  final String message;
  const CitySearchException(this.message);
  @override
  String toString() => message;
}

/// Finds birth cities by name.
abstract class CitySearch {
  Future<List<CitySuggestion>> suggest(String query);
  Future<BirthCity> resolve(CitySuggestion suggestion);

  /// The implementation the app uses. Tests replace it with a fake.
  static CitySearch instance = kIsWeb ? DemoCitySearch() : AppleMapsCitySearch();
}

/// Apple Maps search through the native iOS bridge in `AppDelegate.swift`.
class AppleMapsCitySearch implements CitySearch {
  static const _channel = MethodChannel('sidereal_sky/city_search');
  static const _timeout = Duration(seconds: 10);

  @override
  Future<List<CitySuggestion>> suggest(String query) async {
    try {
      final raw = await _channel
          .invokeListMethod<Map<dynamic, dynamic>>('suggest', {'query': query})
          .timeout(_timeout);
      return [
        for (final m in raw ?? const <Map<dynamic, dynamic>>[])
          CitySuggestion(m['title'] as String? ?? '', m['subtitle'] as String? ?? ''),
      ];
    } catch (e) {
      throw const CitySearchException("Couldn't search right now. Check your connection and try again.");
    }
  }

  @override
  Future<BirthCity> resolve(CitySuggestion suggestion) async {
    final Map<dynamic, dynamic>? m;
    try {
      m = await _channel
          .invokeMapMethod<dynamic, dynamic>('resolve', {'title': suggestion.title, 'subtitle': suggestion.subtitle})
          .timeout(_timeout);
    } catch (e) {
      throw const CitySearchException("Couldn't look up that place. Check your connection and try again.");
    }
    final tz = m?['tz'] as String?;
    if (m == null || tz == null || tz.isEmpty) {
      throw const CitySearchException("Couldn't find a time zone for that place. Try a nearby larger city.");
    }
    return BirthCity(
      name: m['name'] as String? ?? suggestion.title,
      region: m['region'] as String? ?? '',
      country: m['country'] as String? ?? '',
      latitude: (m['lat'] as num).toDouble(),
      longitude: (m['lon'] as num).toDouble(),
      timeZone: tz,
    );
  }
}

/// A tiny built-in list used only in the web preview build (Apple Maps isn't
/// available there). Never used on iPhone.
class DemoCitySearch implements CitySearch {
  static const barcelona =
      BirthCity(name: 'Barcelona', region: 'Catalonia', country: 'Spain', latitude: 41.3874, longitude: 2.1686, timeZone: 'Europe/Madrid');

  static const cities = [
    barcelona,
    BirthCity(name: 'Buenos Aires', region: 'Buenos Aires', country: 'Argentina', latitude: -34.6037, longitude: -58.3816, timeZone: 'America/Argentina/Buenos_Aires'),
    BirthCity(name: 'Brooklyn', region: 'New York', country: 'United States', latitude: 40.6782, longitude: -73.9442, timeZone: 'America/New_York'),
    BirthCity(name: 'London', region: 'England', country: 'United Kingdom', latitude: 51.5072, longitude: -0.1276, timeZone: 'Europe/London'),
    BirthCity(name: 'Los Angeles', region: 'California', country: 'United States', latitude: 34.0522, longitude: -118.2437, timeZone: 'America/Los_Angeles'),
    BirthCity(name: 'Mumbai', region: 'Maharashtra', country: 'India', latitude: 19.0760, longitude: 72.8777, timeZone: 'Asia/Kolkata'),
    BirthCity(name: 'Sydney', region: 'New South Wales', country: 'Australia', latitude: -33.8688, longitude: 151.2093, timeZone: 'Australia/Sydney'),
    BirthCity(name: 'Tokyo', region: 'Tokyo', country: 'Japan', latitude: 35.6762, longitude: 139.6503, timeZone: 'Asia/Tokyo'),
  ];

  @override
  Future<List<CitySuggestion>> suggest(String query) async {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return [];
    return [
      for (final c in cities)
        if (c.name.toLowerCase().startsWith(q)) CitySuggestion(c.name, '${c.region}, ${c.country}'),
    ];
  }

  @override
  Future<BirthCity> resolve(CitySuggestion s) async => cities.firstWhere((c) => c.name == s.title);
}

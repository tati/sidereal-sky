/// A birth place chosen from city search. Stored only on the device.
class BirthCity {
  final String name;
  final String region;
  final String country;
  final double latitude;
  final double longitude;

  /// IANA time zone ID, e.g. "Europe/Madrid".
  final String timeZone;

  const BirthCity({
    required this.name,
    required this.region,
    required this.country,
    required this.latitude,
    required this.longitude,
    required this.timeZone,
  });

  /// "Barcelona, Spain" (falls back to the region when there's no country).
  String get displayName =>
      [name, country.isNotEmpty ? country : region].where((s) => s.isNotEmpty).join(', ');

  bool get isSouthernHemisphere => latitude < 0;

  Map<String, dynamic> toJson() => {
        'name': name,
        'region': region,
        'country': country,
        'lat': latitude,
        'lon': longitude,
        'tz': timeZone,
      };

  factory BirthCity.fromJson(Map<String, dynamic> j) => BirthCity(
        name: j['name'] as String? ?? '',
        region: j['region'] as String? ?? '',
        country: j['country'] as String? ?? '',
        latitude: (j['lat'] as num).toDouble(),
        longitude: (j['lon'] as num).toDouble(),
        timeZone: j['tz'] as String,
      );

  @override
  bool operator ==(Object other) =>
      other is BirthCity &&
      other.name == name &&
      other.region == region &&
      other.country == country &&
      other.latitude == latitude &&
      other.longitude == longitude &&
      other.timeZone == timeZone;

  @override
  int get hashCode => Object.hash(name, region, country, latitude, longitude, timeZone);
}

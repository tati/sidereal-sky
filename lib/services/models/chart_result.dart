import '../../utils/astro_utils.dart';

/// Where one body (or the Ascendant) sits in a birth chart.
class BodyPosition {
  /// Sidereal longitude in degrees, 0–360. When the birth time is unknown,
  /// this is the midday value.
  final double longitude;

  /// Ecliptic latitude (degrees) and distance from Earth (km), as NASA sends
  /// them. Used for the exact Moon phase; 0/null in charts saved before this.
  final double latitude;
  final double? distance;

  /// True when the birth time is unknown, so [longitude] is approximate.
  final bool approximate;

  /// Set when the body changed sign during the birth day (unknown time only):
  /// the sign it started the day in, the sign it moved into, and the local
  /// wall-clock time in the birth city when that happened.
  final String? fromSign;
  final String? toSign;
  final DateTime? changedAt;

  const BodyPosition({
    required this.longitude,
    this.latitude = 0,
    this.distance,
    this.approximate = false,
    this.fromSign,
    this.toSign,
    this.changedAt,
  });

  bool get isAmbiguous => fromSign != null && toSign != null;

  /// The sign to use for a single label or glyph. For an ambiguous body this
  /// is the sign at midday.
  String get sign => getAstrologySign(longitude);

  /// "Libra", or "Libra or Scorpio" when it changed sign that day.
  String get signLabel => isAmbiguous ? '$fromSign or $toSign' : sign;

  Map<String, dynamic> toJson() => {
        'lon': longitude,
        if (latitude != 0) 'lat': latitude,
        if (distance != null) 'dist': distance,
        'approx': approximate,
        if (fromSign != null) 'from': fromSign,
        if (toSign != null) 'to': toSign,
        if (changedAt != null) 'changedAt': changedAt!.toIso8601String(),
      };

  factory BodyPosition.fromJson(Map<String, dynamic> j) => BodyPosition(
        longitude: (j['lon'] as num).toDouble(),
        latitude: (j['lat'] as num?)?.toDouble() ?? 0,
        distance: (j['dist'] as num?)?.toDouble(),
        approximate: j['approx'] as bool? ?? false,
        fromSign: j['from'] as String?,
        toSign: j['to'] as String?,
        changedAt: j['changedAt'] == null ? null : DateTime.parse(j['changedAt'] as String),
      );
}

/// A calculated birth chart.
class ChartResult {
  /// Sun, Moon, Mercury … Pluto, keyed by name.
  final Map<String, BodyPosition> bodies;

  /// Moon phase name at birth (at midday when the time is unknown).
  final String moonPhase;

  /// The Rising sign, or null when the birth time is unknown or the birth
  /// place is too close to a pole for it to be defined.
  final BodyPosition? rising;

  /// A note about the birth time, e.g. when it fell in a daylight-saving gap.
  final String? timeNote;

  const ChartResult({
    required this.bodies,
    required this.moonPhase,
    this.rising,
    this.timeNote,
  });

  Map<String, dynamic> toJson() => {
        'bodies': bodies.map((k, v) => MapEntry(k, v.toJson())),
        'moonPhase': moonPhase,
        if (rising != null) 'rising': rising!.toJson(),
        if (timeNote != null) 'timeNote': timeNote,
      };

  factory ChartResult.fromJson(Map<String, dynamic> j) => ChartResult(
        bodies: (j['bodies'] as Map<String, dynamic>)
            .map((k, v) => MapEntry(k, BodyPosition.fromJson(v as Map<String, dynamic>))),
        moonPhase: j['moonPhase'] as String,
        rising: j['rising'] == null ? null : BodyPosition.fromJson(j['rising'] as Map<String, dynamic>),
        timeNote: j['timeNote'] as String?,
      );
}

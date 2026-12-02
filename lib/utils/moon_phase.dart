import 'dart:math';

/// The Moon's phase, worked out from where the Sun and Moon actually are.
class MoonPhase {
  /// How far the Moon has travelled around from the Sun, 0–360°:
  /// 0 New, 90 First Quarter, 180 Full, 270 Last Quarter.
  final double elongation;

  /// Fraction of the Moon's disc that's lit, 0–1.
  final double illumination;

  const MoonPhase({required this.elongation, required this.illumination});

  bool get waxing => elongation < 180;

  int get percentLit => (illumination * 100).round();

  String get name => moonPhaseName(elongation);

  /// From ecliptic positions as NASA sends them (degrees; distances in any
  /// one unit). Uses the true 3D angle between the Sun and Moon, including the
  /// Moon's latitude (up to ~5° off the Sun's path), and, when distances are
  /// given, the exact Sun–Moon–Earth phase angle (Meeus, Astronomical
  /// Algorithms, ch. 48).
  factory MoonPhase.fromEcliptic({
    required double sunLongitude,
    required double moonLongitude,
    double sunLatitude = 0,
    double moonLatitude = 0,
    double? sunDistance,
    double? moonDistance,
  }) {
    double rad(double d) => d * pi / 180;
    final dLon = ((moonLongitude - sunLongitude) % 360 + 360) % 360;

    final cosE = sin(rad(sunLatitude)) * sin(rad(moonLatitude)) +
        cos(rad(sunLatitude)) * cos(rad(moonLatitude)) * cos(rad(dLon));
    final e = acos(cosE.clamp(-1.0, 1.0)); // 0..π, radians

    // Phase angle i at the Moon (Sun–Moon–Earth). Without distances, i ≈ 180° − E.
    final double i = (sunDistance != null && moonDistance != null && sunDistance > 0 && moonDistance > 0)
        ? atan2(sunDistance * sin(e), moonDistance - sunDistance * cos(e))
        : pi - e;

    final eDeg = e * 180 / pi;
    return MoonPhase(
      elongation: dLon < 180 ? eDeg : 360 - eDeg,
      illumination: ((1 + cos(i)) / 2).clamp(0.0, 1.0),
    );
  }

  /// When only longitudes are known (e.g. older saved charts).
  factory MoonPhase.fromElongation(double elongation) {
    final e = ((elongation % 360) + 360) % 360;
    return MoonPhase(elongation: e, illumination: (1 - cos(e * pi / 180)) / 2);
  }
}

/// Phase name for an elongation (0–360°). New, First Quarter, Full and Last
/// Quarter are moments, so those names are only used within about a day of
/// them (the Moon gains ~12.2° a day on the Sun); in between it's a crescent
/// or gibbous.
String moonPhaseName(double elongation) {
  final e = ((elongation % 360) + 360) % 360;
  const day = 12.2;
  if (e < day || e >= 360 - day) return 'New Moon';
  if (e < 90 - day) return 'Waxing Crescent';
  if (e < 90 + day) return 'First Quarter';
  if (e < 180 - day) return 'Waxing Gibbous';
  if (e < 180 + day) return 'Full Moon';
  if (e < 270 - day) return 'Waning Gibbous';
  if (e < 270 + day) return 'Last Quarter';
  return 'Waning Crescent';
}

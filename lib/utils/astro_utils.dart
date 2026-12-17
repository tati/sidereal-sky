import 'dart:math';

String getAstrologySign(double longitude) {
  if (longitude >= 0 && longitude < 30) return 'Aries';
  if (longitude >= 30 && longitude < 60) return 'Taurus';
  if (longitude >= 60 && longitude < 90) return 'Gemini';
  if (longitude >= 90 && longitude < 120) return 'Cancer';
  if (longitude >= 120 && longitude < 150) return 'Leo';
  if (longitude >= 150 && longitude < 180) return 'Virgo';
  if (longitude >= 180 && longitude < 210) return 'Libra';
  if (longitude >= 210 && longitude < 240) return 'Scorpio';
  if (longitude >= 240 && longitude < 270) return 'Sagittarius';
  if (longitude >= 270 && longitude < 300) return 'Capricorn';
  if (longitude >= 300 && longitude < 330) return 'Aquarius';
  if (longitude >= 330 && longitude < 360) return 'Pisces';
  return 'Unknown';
}

/// Degrees and minutes within the sign, e.g. 224.6324° → "14°38′".
String formatDegreeInSign(double longitude) {
  // Clamp so 29°59.8′ doesn't round up to "0°00′" while the sign label says the old sign.
  final totalMinutes = ((longitude % 30) * 60).round().clamp(0, 30 * 60 - 1);
  final deg = (totalMinutes ~/ 60) % 30;
  final min = totalMinutes % 60;
  return '$deg°${min.toString().padLeft(2, '0')}′';
}

/// General precession in longitude since J2000.0, in degrees (IAU 2006,
/// Capitaine et al. 2003). How far the equinox has slid back along the
/// ecliptic between 1 Jan 2000 and [utc].
double precessionSinceJ2000(DateTime utc) {
  final t = (julianDate(utc) - 2451545.0) / 36525.0;
  final arcsec = 5028.796195 * t + 1.1054348 * t * t + 0.00007964 * t * t * t;
  return arcsec / 3600.0;
}

/// Lahiri (Chitrapaksha) ayanamsa in degrees, defined the same way as Swiss
/// Ephemeris' SE_SIDM_LAHIRI: 23.245524743° at JD 2435553.5 (21 Mar 1956),
/// carried forward by general precession. About 23°51′25″ at J2000 and
/// 24°14′ in December 2026.
double calculateLahiriAyanamsa(DateTime date) {
  const lahiriEpochValue = 23.245524743;
  final lahiriEpoch = DateTime.fromMillisecondsSinceEpoch(
    ((2435553.5 - 2440587.5) * 86400000).round(),
    isUtc: true,
  );
  return lahiriEpochValue + precessionSinceJ2000(date) - precessionSinceJ2000(lahiriEpoch);
}

double adjustToSidereal(double longitude, double ayanamsa) {
  double adjusted = longitude - ayanamsa;
  if (adjusted < 0) adjusted += 360;
  return adjusted;
}

/// Julian Date for a moment in time (UTC), including fractions of a second.
double julianDate(DateTime utc) =>
    utc.toUtc().millisecondsSinceEpoch / 86400000.0 + 2440587.5;

/// Greenwich Mean Sidereal Time in degrees (Meeus, Astronomical Algorithms, eq. 12.4).
double greenwichMeanSiderealTime(DateTime utc) {
  final jd = julianDate(utc);
  final t = (jd - 2451545.0) / 36525.0;
  final gmst = 280.46061837 +
      360.98564736629 * (jd - 2451545.0) +
      0.000387933 * t * t -
      t * t * t / 38710000.0;
  return ((gmst % 360) + 360) % 360;
}

/// Mean obliquity of the ecliptic in degrees (Meeus eq. 22.2, low-order terms).
double meanObliquity(DateTime utc) {
  final t = (julianDate(utc) - 2451545.0) / 36525.0;
  return 23.439291111 - 0.013004167 * t - 0.000000164 * t * t + 0.000000504 * t * t * t;
}

/// Tropical ecliptic longitude (degrees) rising on the eastern horizon, for a
/// given local sidereal time and latitude. Returns null near the poles, where
/// the Ascendant is undefined or swings wildly.
double? tropicalAscendant(double lstDeg, double latDeg, double obliquityDeg) {
  if (latDeg.abs() > 66.0) return null;
  final ramc = lstDeg * pi / 180;
  final phi = latDeg * pi / 180;
  final eps = obliquityDeg * pi / 180;
  final asc = atan2(cos(ramc), -(sin(ramc) * cos(eps) + tan(phi) * sin(eps)));
  return ((asc * 180 / pi) % 360 + 360) % 360;
}

/// Sidereal (Lahiri) Ascendant in degrees for a birth moment and place, or
/// null where it isn't defined (|latitude| > 66°). East longitudes are positive.
double? siderealAscendant(DateTime utc, double latDeg, double lonDeg) {
  final lst = ((greenwichMeanSiderealTime(utc) + lonDeg) % 360 + 360) % 360;
  final asc = tropicalAscendant(lst, latDeg, meanObliquity(utc));
  if (asc == null) return null;
  return adjustToSidereal(asc, calculateLahiriAyanamsa(utc)) % 360;
}

/// Sidereal Rising sign name, or null where it isn't defined.
String? calculateRisingSign(DateTime utcDt, double latDeg, double lonDeg) {
  final asc = siderealAscendant(utcDt, latDeg, lonDeg);
  return asc == null ? null : getAstrologySign(asc);
}

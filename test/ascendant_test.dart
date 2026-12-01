import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:sidereal_sky/utils/astro_utils.dart';

void main() {
  group('greenwichMeanSiderealTime', () {
    test('matches Meeus example 12.a (1987 Apr 10, 0h UT)', () {
      // 13h10m46.3668s = 197.693195°
      expect(greenwichMeanSiderealTime(DateTime.utc(1987, 4, 10)), closeTo(197.693195, 1e-4));
    });

    test('matches Meeus example 12.b (1987 Apr 10, 19:21 UT)', () {
      // 8h34m57.0896s = 128.7378734°
      expect(greenwichMeanSiderealTime(DateTime.utc(1987, 4, 10, 19, 21)), closeTo(128.7378734, 1e-4));
    });
  });

  group('tropicalAscendant', () {
    const eps = 23.4393;

    test('on the equator, follows sidereal time a quarter-turn ahead', () {
      // At LST 0h the 0° Aries point is on the meridian, so 0° Cancer rises.
      expect(tropicalAscendant(0, 0, eps), closeTo(90, 1e-9));
      expect(tropicalAscendant(90, 0, eps), closeTo(180, 1e-9));
      expect(tropicalAscendant(180, 0, eps), closeTo(270, 1e-9));
      expect(tropicalAscendant(270, 0, eps), closeTo(0, 1e-9));
    });

    test('is a point on the EASTERN horizon at any latitude and time', () {
      final rng = Random(42);
      final e = eps * pi / 180;
      for (var i = 0; i < 500; i++) {
        final lst = rng.nextDouble() * 360;
        final lat = rng.nextDouble() * 130 - 65; // -65..65
        final lambda = tropicalAscendant(lst, lat, eps)! * pi / 180;

        // Ecliptic -> equatorial
        final ra = atan2(sin(lambda) * cos(e), cos(lambda));
        final dec = asin(sin(lambda) * sin(e));
        final h = lst * pi / 180 - ra; // hour angle
        final phi = lat * pi / 180;
        final alt = asin(sin(phi) * sin(dec) + cos(phi) * cos(dec) * cos(h));

        expect(alt * 180 / pi, closeTo(0, 1e-6), reason: 'on the horizon (lst=$lst lat=$lat)');
        expect(sin(h), lessThan(0), reason: 'rising in the east, not setting (lst=$lst lat=$lat)');
      }
    });

    test('is undefined in polar regions', () {
      expect(tropicalAscendant(0, 70, eps), isNull);
      expect(tropicalAscendant(0, -70, eps), isNull);
    });
  });

  group('siderealAscendant', () {
    test('is the tropical Ascendant minus the ayanamsa', () {
      final utc = DateTime.utc(1991, 8, 27, 12, 30);
      const lat = 41.3874, lon = 2.1686; // Barcelona
      final lst = (greenwichMeanSiderealTime(utc) + lon) % 360;
      final tropical = tropicalAscendant(lst, lat, meanObliquity(utc))!;
      final expected = (tropical - calculateLahiriAyanamsa(utc) + 360) % 360;
      expect(siderealAscendant(utc, lat, lon), closeTo(expected, 1e-9));
    });

    test('moves through all twelve signs in about a day', () {
      final signs = <String>{};
      final start = DateTime.utc(2000, 1, 1);
      for (var m = 0; m < 24 * 60; m += 10) {
        signs.add(calculateRisingSign(start.add(Duration(minutes: m)), 40.7, -74.0)!);
      }
      expect(signs, hasLength(12));
    });
  });
}

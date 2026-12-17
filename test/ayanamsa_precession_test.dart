import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:sidereal_sky/services/astro_service.dart';
import 'package:sidereal_sky/utils/astro_utils.dart';

/// One Horizons VECTORS row at [stamp] (e.g. "2026-Dec-17 15:45:00.0000")
/// pointing at ecliptic longitude [lonJ2000] in the J2000 frame.
String horizonsAt(String stamp, double lonJ2000) {
  String e(double v) => v.toStringAsExponential(15).toUpperCase();
  final r = lonJ2000 * math.pi / 180;
  final result = '\$\$SOE\n'
      '2461392.156250000 = A.D. $stamp TDB \n'
      ' X = ${e(1.47e8 * math.cos(r))} Y = ${e(1.47e8 * math.sin(r))} Z = 0.000000000000000E+00\n'
      ' VX= 1.0E-01 VY= 1.0E-01 VZ= 1.0E-02\n'
      '\$\$EOE\n';
  return jsonEncode({'result': result});
}

double arcmin(double degrees) => degrees * 60;

void main() {
  group('precessionSinceJ2000', () {
    test('is zero at J2000.0', () {
      expect(precessionSinceJ2000(DateTime.utc(2000, 1, 1, 12)), closeTo(0, 1e-6));
    });

    test('is about 22.6′ on 17 Dec 2026 (the size of the reported bug)', () {
      expect(arcmin(precessionSinceJ2000(DateTime.utc(2026, 12, 17, 15, 45))), closeTo(22.6, 0.1));
    });

    test('runs about 50.29″ per year', () {
      final a = precessionSinceJ2000(DateTime.utc(2020, 1, 1));
      final b = precessionSinceJ2000(DateTime.utc(2030, 1, 1));
      expect((b - a) * 3600 / 10, closeTo(50.29, 0.05));
    });
  });

  group('calculateLahiriAyanamsa', () {
    test('matches the Lahiri definition at its 1956 epoch', () {
      final epoch = DateTime.fromMillisecondsSinceEpoch(((2435553.5 - 2440587.5) * 86400000).round(), isUtc: true);
      expect(calculateLahiriAyanamsa(epoch), closeTo(23.245524743, 1e-9));
    });

    test('is about 23°51′25″ at J2000', () {
      expect(calculateLahiriAyanamsa(DateTime.utc(2000, 1, 1, 12)), closeTo(23 + 51 / 60 + 25 / 3600, 2 / 3600));
    });

    test('is about 24°13′–24°14′ on 17 Dec 2026 (astro-seek: 24°13′)', () {
      expect(arcmin(calculateLahiriAyanamsa(DateTime.utc(2026, 12, 17, 15, 45)) - 24), closeTo(13.5, 1));
    });
  });

  group('Reference chart: 17 Dec 2026, 15:45 UTC (astro-seek, Lahiri)', () {
    // Each body's J2000-frame longitude, as JPL would send it, worked back from
    // the reference sidereal position: J2000 = sidereal + ayanamsa − precession.
    final when = DateTime.utc(2026, 12, 17, 15, 45);
    const stamp = '2026-Dec-17 15:45:00.0000';
    final reference = {
      'Sun': 240 + 1 + 28 / 60, // 1°28′ Sagittarius
      'Moon': 330 + 6 + 23 / 60, // 6°23′ Pisces
      'Jupiter': 120 + 2 + 45 / 60, // 2°45′ Leo
      'Saturn': 330 + 13 + 44 / 60, // 13°44′ Pisces
      'Pluto': 270 + 9 + 43 / 60, // 9°43′ Capricorn
    };

    reference.forEach((body, expectedSidereal) {
      // astro-seek displays positions and the ayanamsa in whole arcminutes
      // (truncated), so up to ~1′ either way is rounding, not error. Before the
      // fix these were all ~22′ off.
      test('$body lands within 1.5′ of the reference', () {
        // Real ayanamsa used by astro-seek for this moment: 24°13′.
        const refAyanamsa = 24 + 13 / 60;
        final lonJ2000 = expectedSidereal + refAyanamsa - precessionSinceJ2000(when);
        final parsed = AstroService.parseAstroData(horizonsAt(stamp, lonJ2000)).single;
        final sidereal = adjustToSidereal(parsed.longitude, calculateLahiriAyanamsa(when)) % 360;
        expect(arcmin((sidereal - expectedSidereal).abs()), lessThan(1.5),
            reason: '$body: got ${formatDegreeInSign(sidereal)} ${getAstrologySign(sidereal)}');
      });
    });

    test('without the precession step, positions come out ~22′ low (the original bug)', () {
      final lonJ2000 = reference['Sun']! + 24 + 13 / 60 - precessionSinceJ2000(when);
      final buggy = adjustToSidereal(lonJ2000, calculateLahiriAyanamsa(when)) % 360;
      expect(arcmin(reference['Sun']! - buggy), closeTo(22.6, 1.2));
    });
  });
}

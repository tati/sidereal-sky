import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:sidereal_sky/utils/moon_phase.dart';
import 'package:sidereal_sky/widgets/moon_phase_widget.dart';

const sunKm = 1.496e8;
const moonKm = 384400.0;

void main() {
  group('MoonPhase.fromEcliptic', () {
    test('first quarter: about half lit, waxing', () {
      final p = MoonPhase.fromEcliptic(sunLongitude: 0, moonLongitude: 90, sunDistance: sunKm, moonDistance: moonKm);
      expect(p.waxing, isTrue);
      expect(p.name, 'First Quarter');
      expect(p.illumination, closeTo(0.5, 0.005));
    });

    test('full and new', () {
      expect(MoonPhase.fromEcliptic(sunLongitude: 10, moonLongitude: 190).percentLit, 100);
      expect(MoonPhase.fromEcliptic(sunLongitude: 10, moonLongitude: 10).percentLit, 0);
    });

    test('waning when the Moon is less than 180° behind the Sun', () {
      final p = MoonPhase.fromEcliptic(sunLongitude: 100, moonLongitude: 10, sunDistance: sunKm, moonDistance: moonKm);
      expect(p.waxing, isFalse);
      expect(p.elongation, closeTo(270, 1e-9));
      expect(p.name, 'Last Quarter');
    });

    test("uses the Moon's latitude: a New Moon 5° off the Sun's path isn't quite zero", () {
      final flat = MoonPhase.fromEcliptic(sunLongitude: 0, moonLongitude: 0);
      final tilted = MoonPhase.fromEcliptic(sunLongitude: 0, moonLongitude: 0, moonLatitude: 5);
      expect(flat.illumination, 0);
      expect(tilted.elongation, closeTo(5, 1e-9));
      expect(tilted.illumination, greaterThan(0.001));
    });

    test("uses distances: the Moon is a hair under half lit at elongation 90°", () {
      // The Sun is ~390 Moon-distances away, so the phase angle is just under 90°.
      final exact = MoonPhase.fromEcliptic(sunLongitude: 0, moonLongitude: 90, sunDistance: sunKm, moonDistance: moonKm);
      final approx = MoonPhase.fromEcliptic(sunLongitude: 0, moonLongitude: 90);
      expect(exact.illumination, isNot(equals(approx.illumination)));
      expect((exact.illumination - approx.illumination).abs(), lessThan(0.005));
    });

    test('wraps across 0° Aries', () {
      final p = MoonPhase.fromEcliptic(sunLongitude: 350, moonLongitude: 80);
      expect(p.elongation, closeTo(90, 1e-9));
      expect(p.waxing, isTrue);
    });
  });

  group('moonPhaseName', () {
    test('quarter, full and new names only within about a day of the moment', () {
      expect(moonPhaseName(5), 'New Moon');
      expect(moonPhaseName(20), 'Waxing Crescent');
      expect(moonPhaseName(85), 'First Quarter');
      expect(moonPhaseName(100), 'First Quarter');
      expect(moonPhaseName(105), 'Waxing Gibbous');
      expect(moonPhaseName(160), 'Waxing Gibbous');
      expect(moonPhaseName(175), 'Full Moon');
      expect(moonPhaseName(200), 'Waning Gibbous');
      expect(moonPhaseName(265), 'Last Quarter');
      expect(moonPhaseName(300), 'Waning Crescent');
      expect(moonPhaseName(355), 'New Moon');
    });
  });

  group('MoonLitClipper.litPath', () {
    const size = Size(200, 200);
    const left = Offset(15, 100), center = Offset(100, 100), right = Offset(185, 100);

    bool lit(Offset p, {required double k, required bool waxing}) =>
        MoonLitClipper.litPath(size, illumination: k, waxing: waxing).contains(p);

    test('new moon: nothing lit', () {
      expect([left, center, right].any((p) => lit(p, k: 0, waxing: true)), isFalse);
    });

    test('waxing crescent: only the right edge', () {
      expect(lit(right, k: 0.15, waxing: true), isTrue);
      expect(lit(center, k: 0.15, waxing: true), isFalse);
      expect(lit(left, k: 0.15, waxing: true), isFalse);
    });

    test('first quarter: the right half', () {
      expect(lit(right, k: 0.5, waxing: true), isTrue);
      expect(lit(const Offset(105, 100), k: 0.5, waxing: true), isTrue);
      expect(lit(const Offset(95, 100), k: 0.5, waxing: true), isFalse);
    });

    test('waxing gibbous: right and center, not the left edge', () {
      expect(lit(right, k: 0.85, waxing: true), isTrue);
      expect(lit(center, k: 0.85, waxing: true), isTrue);
      expect(lit(left, k: 0.85, waxing: true), isFalse);
    });

    test('full: everything', () {
      expect([left, center, right].every((p) => lit(p, k: 1, waxing: true)), isTrue);
    });

    test('waning crescent mirrors to the left edge', () {
      expect(lit(left, k: 0.15, waxing: false), isTrue);
      expect(lit(right, k: 0.15, waxing: false), isFalse);
    });

    test('lit area matches the lit fraction', () {
      for (final k in [0.1, 0.3, 0.5, 0.7, 0.9]) {
        final path = MoonLitClipper.litPath(size, illumination: k, waxing: true);
        var inside = 0, total = 0;
        for (var x = 0.5; x < 200; x += 2) {
          for (var y = 0.5; y < 200; y += 2) {
            if (Offset(x - 100, y - 100).distance < 100) {
              total++;
              if (path.contains(Offset(x, y))) inside++;
            }
          }
        }
        expect(inside / total, closeTo(k, 0.02), reason: 'k=$k');
      }
    });
  });
}

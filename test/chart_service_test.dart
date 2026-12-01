import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sidereal_sky/services/birth_info_service.dart';
import 'package:sidereal_sky/services/chart_service.dart';
import 'package:sidereal_sky/services/models/birth_city.dart';
import 'package:timezone/timezone.dart' as tz;

const barcelona = BirthCity(
  name: 'Barcelona', region: 'Catalonia', country: 'Spain',
  latitude: 41.3874, longitude: 2.1686, timeZone: 'Europe/Madrid',
);
const newYork = BirthCity(
  name: 'New York', region: 'NY', country: 'United States',
  latitude: 40.7128, longitude: -74.0060, timeZone: 'America/New_York',
);
const tromso = BirthCity(
  name: 'Tromsø', region: 'Troms', country: 'Norway',
  latitude: 69.6492, longitude: 18.9553, timeZone: 'Europe/Oslo',
);

/// A fake Horizons response with one vector row per [tropicalLons] entry.
String horizons(List<double> tropicalLons) {
  String e(double v) => v.toStringAsExponential(15).toUpperCase();
  final rows = StringBuffer();
  for (final lon in tropicalLons) {
    final r = lon * math.pi / 180;
    rows
      ..writeln('2461005.500000000 = A.D. 2026-Nov-26 00:00:00.0000 TDB ')
      ..writeln(' X = ${e(1e8 * math.cos(r))} Y = ${e(1e8 * math.sin(r))} Z = 0.000000000000000E+00')
      ..writeln(' VX= 1.0E-01 VY= 1.0E-01 VZ= 1.0E-02')
      ..writeln(' LT= 1.0E+00 RG= 1.0E+05 RR= 1.0E-02');
  }
  return '{"result":"\$\$SOE\\n${rows.toString().replaceAll('\n', '\\n')}\$\$EOE\\n"}';
}

void main() {
  ChartService.ensureTimeZones();

  group('resolve', () {
    test('uses the birth city\'s historical time zone, including summer time', () {
      final m = ChartService.resolve(const BirthInfo(year: 1991, month: 8, day: 27, hour: 14, minute: 30, city: barcelona));
      expect(m.utc, DateTime.utc(1991, 8, 27, 12, 30)); // CEST, UTC+2
      expect(m.note, isNull);
    });

    test('same wall time in winter is UTC+1', () {
      final m = ChartService.resolve(const BirthInfo(year: 1991, month: 1, day: 27, hour: 14, minute: 30, city: barcelona));
      expect(m.utc, DateTime.utc(1991, 1, 27, 13, 30));
    });

    test('a time skipped by spring-forward moves ahead, with a note', () {
      final m = ChartService.resolve(const BirthInfo(year: 2021, month: 3, day: 14, hour: 2, minute: 30, city: newYork));
      expect(m.utc, DateTime.utc(2021, 3, 14, 7, 30)); // 3:30 AM EDT
      expect(m.note, contains("didn't exist"));
    });

    test('a time repeated by fall-back uses the first one, with a note', () {
      final m = ChartService.resolve(const BirthInfo(year: 2021, month: 11, day: 7, hour: 1, minute: 30, city: newYork));
      expect(m.utc, DateTime.utc(2021, 11, 7, 5, 30)); // 1:30 AM EDT
      expect(m.note, contains('happened twice'));
    });

    test('unknown time: the birth day is midnight to midnight in the birth city', () {
      final m = ChartService.resolve(const BirthInfo(year: 2021, month: 3, day: 14, city: newYork));
      expect(m.utc, isNull);
      expect(m.dayStartUtc, DateTime.utc(2021, 3, 14, 5)); // EST
      expect(m.dayEndUtc, DateTime.utc(2021, 3, 15, 4)); // EDT: a 23-hour day
    });

    test('needs a city', () {
      expect(() => ChartService.resolve(const BirthInfo(year: 1990, month: 1, day: 1, hour: 0, minute: 0)),
          throwsA(isA<ChartException>()));
    });
  });

  group('positionOverDay', () {
    final utc = tz.getLocation('UTC');
    final start = DateTime.utc(2000, 1, 1);
    final end = DateTime.utc(2000, 1, 2);

    test('stays in one sign: a single approximate sign at midday', () {
      final p = ChartService.positionOverDay(181, 194, start, end, utc);
      expect(p.isAmbiguous, isFalse);
      expect(p.sign, 'Libra');
      expect(p.longitude, closeTo(187.5, 1e-9));
      expect(p.approximate, isTrue);
    });

    test('Moon crosses Libra → Scorpio: both signs and when it happened', () {
      // 205° → 218°: crosses 210° after 5/13 of the day ≈ 09:14.
      final p = ChartService.positionOverDay(205, 218, start, end, utc);
      expect(p.signLabel, 'Libra or Scorpio');
      expect(p.changedAt, DateTime(2000, 1, 1, 9, 13));
    });

    test('wraps from Pisces into Aries', () {
      final p = ChartService.positionOverDay(355, 8, start, end, utc);
      expect(p.signLabel, 'Pisces or Aries');
      expect(p.longitude, closeTo(1.5, 1e-9));
      expect(p.changedAt, DateTime(2000, 1, 1, 9, 13));
    });

    test('retrograde movement back across a boundary', () {
      final p = ChartService.positionOverDay(30.2, 29.8, start, end, utc);
      expect(p.signLabel, 'Taurus or Aries');
      expect(p.changedAt, DateTime(2000, 1, 1, 12, 0));
    });

    test('reports the change in the birth city\'s local time', () {
      final ny = tz.getLocation('America/New_York');
      final p = ChartService.positionOverDay(205, 218, DateTime.utc(2000, 1, 1, 5), DateTime.utc(2000, 1, 2, 5), ny);
      expect(p.changedAt, DateTime(2000, 1, 1, 9, 13)); // local, not UTC
    });
  });

  group('calculate', () {
    // Tropical longitudes chosen so sidereal = tropical - ~23.7° lands mid-sign.
    const tropical = {
      '10': 160.0, '301': 340.0, '199': 150.0, '299': 140.0, '499': 175.0,
      '599': 145.0, '699': 300.0, '799': 280.0, '899': 285.0, '999': 230.0,
    };

    test('known time: all bodies, moon phase, and a Rising sign', () async {
      final steps = <String>{};
      final client = MockClient((r) async {
        steps.add(r.url.queryParameters['STEP_SIZE']!);
        return http.Response(horizons([tropical[r.url.queryParameters['COMMAND']]!]), 200);
      });
      final arrived = <String>[];
      final chart = await http.runWithClient(
        () => ChartService.calculate(
          const BirthInfo(year: 1991, month: 8, day: 27, hour: 14, minute: 30, city: barcelona),
          onBody: (name, _) => arrived.add(name),
        ),
        () => client,
      );

      expect(chart.bodies.keys, containsAll(chartBodies.keys));
      expect(arrived.take(2), unorderedEquals(['Sun', 'Moon']));
      expect(chart.bodies['Sun']!.sign, 'Leo'); // 160 - 23.7 ≈ 136
      expect(chart.bodies['Moon']!.sign, 'Aquarius'); // 340 - 23.7 ≈ 316
      expect(chart.moonPhase, 'Full Moon');
      expect(chart.rising, isNotNull);
      expect(steps, {'1m'});
    });

    test('unknown time: one request per body spanning the day, no Rising', () async {
      final steps = <String>{};
      final client = MockClient((r) async {
        steps.add(r.url.queryParameters['STEP_SIZE']!);
        final isMoon = r.url.queryParameters['COMMAND'] == '301';
        // The Moon starts near the end of sidereal Aquarius (350 - 23.7 ≈ 326°)
        // and moves 13°, crossing into Pisces. The rest barely move.
        final lon = isMoon ? 350.0 : tropical[r.url.queryParameters['COMMAND']]!;
        final endLon = isMoon ? lon + 13 : lon + 0.5;
        return http.Response(horizons([lon, endLon]), 200);
      });
      final chart = await http.runWithClient(
        () => ChartService.calculate(const BirthInfo(year: 1991, month: 8, day: 27, city: barcelona)),
        () => client,
      );

      expect(steps, {'1440m'});
      expect(chart.rising, isNull);
      expect(chart.bodies['Moon']!.isAmbiguous, isTrue);
      expect(chart.bodies['Moon']!.signLabel, 'Aquarius or Pisces');
      expect(chart.bodies['Mars']!.isAmbiguous, isFalse);
      expect(chart.bodies['Sun']!.approximate, isTrue);
    });

    test('no Rising sign near the poles', () async {
      final client = MockClient((r) async => http.Response(horizons([tropical[r.url.queryParameters['COMMAND']]!]), 200));
      final chart = await http.runWithClient(
        () => ChartService.calculate(const BirthInfo(year: 1991, month: 8, day: 27, hour: 14, minute: 30, city: tromso)),
        () => client,
      );
      expect(chart.rising, isNull);
    });

    test('fails clearly if the Sun or Moon is unavailable', () async {
      final client = MockClient((r) async => r.url.queryParameters['COMMAND'] == '301'
          ? http.Response('busy', 503)
          : http.Response(horizons([100]), 200));
      expect(
        http.runWithClient(
          () => ChartService.calculate(const BirthInfo(year: 1991, month: 8, day: 27, hour: 14, minute: 30, city: barcelona)),
          () => client,
        ),
        throwsA(isA<ChartException>()),
      );
    });

    test('leaves out a planet NASA cannot return', () async {
      final client = MockClient((r) async => r.url.queryParameters['COMMAND'] == '999'
          ? http.Response('busy', 503)
          : http.Response(horizons([tropical[r.url.queryParameters['COMMAND']]!]), 200));
      final chart = await http.runWithClient(
        () => ChartService.calculate(const BirthInfo(year: 1991, month: 8, day: 27, hour: 14, minute: 30, city: barcelona)),
        () => client,
      );
      expect(chart.bodies.containsKey('Pluto'), isFalse);
      expect(chart.bodies, hasLength(9));
    });
  });
}

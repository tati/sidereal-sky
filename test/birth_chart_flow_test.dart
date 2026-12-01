import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sidereal_sky/screens/birth_chart_screen.dart';
import 'package:sidereal_sky/services/birth_info_service.dart';
import 'package:sidereal_sky/services/city_search_service.dart';
import 'package:sidereal_sky/services/models/birth_city.dart';

/// Fake Horizons: one vector row per longitude.
String horizons(List<double> tropicalLons) {
  String e(double v) => v.toStringAsExponential(15).toUpperCase();
  final rows = StringBuffer();
  for (final lon in tropicalLons) {
    final r = lon * math.pi / 180;
    rows
      ..writeln('2461005.500000000 = A.D. 2026-Nov-26 00:00:00.0000 TDB ')
      ..writeln(' X = ${e(1e8 * math.cos(r))} Y = ${e(1e8 * math.sin(r))} Z = 0.000000000000000E+00')
      ..writeln(' VX= 1.0E-01 VY= 1.0E-01 VZ= 1.0E-02');
  }
  return jsonEncode({'result': '\$\$SOE\n$rows\$\$EOE\n'});
}

const tropical = {
  '10': 160.0, '301': 350.0, '199': 150.0, '299': 140.0, '499': 175.0,
  '599': 145.0, '699': 300.0, '799': 280.0, '899': 285.0, '999': 230.0,
};

/// Answers one row for exact times ("1m" steps) and two rows (start, end of
/// day) for unknown birth times. The Moon moves 13° over a day.
final nasa = MockClient((r) async {
  final cmd = r.url.queryParameters['COMMAND']!;
  final lon = tropical[cmd]!;
  if (r.url.queryParameters['STEP_SIZE'] == '1m') return http.Response(horizons([lon]), 200);
  return http.Response(horizons([lon, lon + (cmd == '301' ? 13 : 0.5)]), 200);
});

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump(const Duration(milliseconds: 400));
  }
}

Future<void> openChartScreen(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1179, 2556);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const MaterialApp(home: BirthChartScreen()));
  await settle(tester);
}

void main() {
  setUp(() => CitySearch.instance = DemoCitySearch());

  testWidgets('a chart saved before birth city existed asks for just the city', (tester) async {
    SharedPreferences.setMockInitialValues({'birth_datetime': '1991-08-27T14:30:00.000'});
    await http.runWithClient(() async {
      await openChartScreen(tester);

      expect(find.textContaining('Add your birth city'), findsOneWidget);
      expect(find.text('August 27, 1991'), findsOneWidget); // date carried over
      expect(find.text('Search for a city'), findsOneWidget);

      // Search and pick Barcelona.
      await tester.tap(find.text('Search for a city'));
      await settle(tester);
      await tester.enterText(find.byKey(const Key('city-search-field')), 'Bar');
      await settle(tester);
      await tester.tap(find.text('Barcelona'));
      await settle(tester);
      expect(find.text('Barcelona, Spain'), findsOneWidget);

      await tester.tap(find.text('Calculate My Chart'));
      await settle(tester);

      expect(find.textContaining('Barcelona, Spain'), findsOneWidget);
      expect(find.textContaining(RegExp(r'2:30\sPM')), findsOneWidget);
      expect(find.textContaining('Rising'), findsWidgets);
      expect(find.text('Rising\nneeds birth time'), findsNothing);
      expect(find.text('Your Sky Signature'), findsOneWidget);
      // Sun 160° and Moon 350° tropical: a Full Moon, labeled once.
      expect(find.textContaining('Full Moon\nin'), findsOneWidget);
      expect(find.textContaining('Moon Moon'), findsNothing);
    }, () => nasa);

    final saved = await BirthInfoService.load();
    expect(saved!.city!.timeZone, 'Europe/Madrid');
    expect(saved.hour, 14);
  });

  testWidgets('unknown birth time: no Rising, and a Moon that changed sign shows both', (tester) async {
    SharedPreferences.setMockInitialValues({
      'birth_info_v3': jsonEncode(const BirthInfo(year: 1991, month: 8, day: 27, city: DemoCitySearch.barcelona).toJson()),
    });
    await http.runWithClient(() async {
      await openChartScreen(tester);

      expect(find.textContaining('time unknown'), findsOneWidget);
      expect(find.text('Rising\nneeds birth time'), findsOneWidget);
      expect(find.textContaining('Aquarius or Pisces'), findsWidgets);
      expect(find.textContaining('The Moon moved from Aquarius into Pisces on your birthday'), findsOneWidget);
      expect(find.text('If your Moon is in Aquarius'), findsOneWidget);
      expect(find.text('If your Moon is in Pisces'), findsOneWidget);
    }, () => nasa);
  });

  testWidgets('Edit opens the form with the saved details filled in', (tester) async {
    SharedPreferences.setMockInitialValues({
      'birth_info_v3': jsonEncode(
          const BirthInfo(year: 1991, month: 8, day: 27, hour: 14, minute: 30, city: DemoCitySearch.barcelona).toJson()),
    });
    await http.runWithClient(() async {
      await openChartScreen(tester);
      await tester.tap(find.text('Edit'));
      await settle(tester);

      expect(find.text('August 27, 1991'), findsOneWidget);
      expect(find.textContaining(RegExp(r'^2:30\sPM$')), findsOneWidget);
      expect(find.text('Barcelona, Spain'), findsOneWidget);

      // Switching to "I don't know my birth time" and recalculating.
      await tester.tap(find.byKey(const Key('time-unknown')));
      await tester.pump();
      expect(find.text('Unknown'), findsOneWidget);
      await tester.tap(find.text('Calculate My Chart'));
      await settle(tester);
      expect(find.text('Rising\nneeds birth time'), findsOneWidget);
    }, () => nasa);
  });

  testWidgets('Calculate stays disabled until a city is chosen', (tester) async {
    SharedPreferences.setMockInitialValues({'birth_datetime': '1991-08-27T14:30:00.000'});
    await http.runWithClient(() async {
      await openChartScreen(tester);
      await tester.tap(find.text('Calculate My Chart'));
      await settle(tester);
      expect(find.text('Your Birth Chart'), findsOneWidget);
      expect(find.text('Calculate My Chart'), findsOneWidget, reason: 'still on the form');
    }, () => nasa);
  });

  test('BirthCity round-trips through JSON', () {
    const c = BirthCity(name: 'Sydney', region: 'NSW', country: 'Australia', latitude: -33.87, longitude: 151.21, timeZone: 'Australia/Sydney');
    expect(BirthCity.fromJson(c.toJson()), c);
    expect(c.isSouthernHemisphere, isTrue);
  });
}

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sidereal_sky/main.dart';
import 'package:sidereal_sky/services/planet_service.dart';

import 'jpl_fixture.dart';

/// Pumps the app with [client] standing in for the network, then lets the
/// (real) async HTTP work settle.
Future<void> pumpApp(WidgetTester tester, http.Client client) async {
  // iPhone 15/16 Pro sized screen.
  tester.view.physicalSize = const Size(1179, 2556);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await http.runWithClient(() async {
    await tester.pumpWidget(const AstroDataApp());
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await tester.pump();
  }, () => client);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('shows the offline view with an explainer when NASA is unreachable', (tester) async {
    await pumpApp(tester, MockClient((_) async => throw http.ClientException('offline')));

    expect(find.text('The sky is out of reach'), findsOneWidget);
    expect(find.text('Reload the sky'), findsWidgets);
    expect(find.text('Two zodiacs, one sky'), findsOneWidget);
    // No placeholder sign glyphs pretending to be data.
    expect(find.byKey(const Key('sky-note')), findsNothing);
  });

  testWidgets('stays centered while the sky is still loading', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final client = MockClient((request) async {
      await Future<void>.delayed(const Duration(milliseconds: 100)); // fake network latency
      final isMoon = request.url.queryParameters['COMMAND'] == '301';
      return http.Response(jplVectorResponse(x: isMoon ? -1e5 : 1e8, y: 0), 200);
    });

    await http.runWithClient(() async {
      await tester.pumpWidget(const AstroDataApp());
      await tester.pump(); // first frame: still loading

      expect(find.text('Reading the sky...'), findsOneWidget);
      const screenCenter = 1179 / 3 / 2;
      expect(tester.getCenter(find.text('Sidereal Sky')).dx, closeTo(screenCenter, 1));
      expect(tester.getCenter(find.text('Reading the sky...')).dx, closeTo(screenCenter, 1));
      // The chart button sits at the top right, not drifting toward the middle.
      expect(tester.getTopRight(find.text('✦ Chart')).dx, greaterThan(1179 / 3 - 40));

      // Let all requests (Sun, Moon, 8 planets) finish so no timers are left pending.
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
      expect(find.text('Reading the sky...'), findsNothing);
    }, () => client);
  });

  testWidgets('shows the offline view when NASA returns a server error', (tester) async {
    await pumpApp(tester, MockClient((_) async => http.Response('Service Unavailable', 503)));
    expect(find.text('The sky is out of reach'), findsOneWidget);
  });

  testWidgets('Reload the sky recovers once NASA is back', (tester) async {
    var online = false;
    final client = MockClient((request) async {
      if (!online) throw http.ClientException('offline');
      final isMoon = request.url.queryParameters['COMMAND'] == '301';
      // Sun at 0° and Moon at 180° tropical: a full moon.
      return http.Response(jplVectorResponse(x: isMoon ? -1e5 : 1e8, y: 0), 200);
    });

    await pumpApp(tester, client);
    expect(find.text('The sky is out of reach'), findsOneWidget);

    online = true;
    await http.runWithClient(() async {
      await tester.tap(find.text('Reload the sky').first);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
      await tester.pump();
    }, () => client);

    expect(find.text('The sky is out of reach'), findsNothing);
    expect(find.byKey(const Key('sky-note')), findsOneWidget);
    // The phase under the big Moon, and the sky note leading with tonight's Full Moon.
    expect(find.text('Full Moon · 100% lit'), findsOneWidget);
    expect(find.textContaining('Full Moon tonight in'), findsOneWidget);
    expect(find.text('What is sidereal?'), findsOneWidget);
  });

  testWidgets('"What is sidereal?" opens the explainer', (tester) async {
    final client = MockClient((request) async {
      final isMoon = request.url.queryParameters['COMMAND'] == '301';
      return http.Response(jplVectorResponse(x: isMoon ? -1e5 : 1e8, y: 0), 200);
    });
    await pumpApp(tester, client);

    await tester.ensureVisible(find.text('What is sidereal?'));
    await tester.tap(find.text('What is sidereal?'));
    await tester.pumpAndSettle();
    expect(find.text('The wobble that moved the stars'), findsOneWidget);
  });

  group('planets today', () {
    // Each body gets a distinct tropical longitude so we can check signs.
    // Sidereal = tropical - ~24.2°, so 100° tropical -> ~75.8° -> Gemini.
    const tropical = {
      '10': 244.0, '301': 340.0, // Sun, Moon
      '199': 100.0, '299': 130.0, '499': 160.0, '599': 190.0,
      '699': 220.0, '799': 250.0, '899': 280.0, '999': 310.0,
    };

    http.Response respond(http.Request request) {
      final lon = tropical[request.url.queryParameters['COMMAND']]!;
      final rad = lon * math.pi / 180;
      return http.Response(jplVectorResponse(x: 1e8 * math.cos(rad), y: 1e8 * math.sin(rad)), 200);
    }

    testWidgets('loads all eight planets and saves them for the day', (tester) async {
      final commands = <String>[];
      await pumpApp(tester, MockClient((request) async {
        commands.add(request.url.queryParameters['COMMAND']!);
        return respond(request);
      }));

      for (final name in planetCommands.keys) {
        expect(find.textContaining(name, findRichText: true), findsWidgets, reason: name);
      }
      expect(find.text('The planets today'), findsOneWidget);
      // Mercury at 100° tropical is sidereal Gemini.
      expect(find.text('Gemini'), findsOneWidget);
      expect(commands.where((c) => planetCommands.containsValue(c)), hasLength(8));

      final saved = await PlanetService.loadToday(DateTime.now());
      expect(saved, isNotNull);
      expect(saved!.keys, containsAll(planetCommands.keys));
    });

    testWidgets('uses saved positions instead of asking NASA again the same day', (tester) async {
      await PlanetService.saveToday(DateTime.now(), {
        for (final name in planetCommands.keys) name: 75.0, // Gemini
      });

      final commands = <String>[];
      await pumpApp(tester, MockClient((request) async {
        commands.add(request.url.queryParameters['COMMAND']!);
        return respond(request);
      }));

      expect(commands, unorderedEquals(['10', '301']), reason: 'only Sun and Moon are fetched live');
      expect(find.text('Gemini'), findsNWidgets(8));
    });

    testWidgets("ignores yesterday's saved positions", (tester) async {
      await PlanetService.saveToday(DateTime.now().subtract(const Duration(days: 1)), {
        for (final name in planetCommands.keys) name: 75.0,
      });
      final commands = <String>[];
      await pumpApp(tester, MockClient((request) async {
        commands.add(request.url.queryParameters['COMMAND']!);
        return respond(request);
      }));
      expect(commands.where((c) => planetCommands.containsValue(c)), hasLength(8));
    });

    testWidgets('a planet NASA cannot return shows as unavailable, not a fake sign', (tester) async {
      await pumpApp(tester, MockClient((request) async {
        if (request.url.queryParameters['COMMAND'] == '999') {
          return http.Response('Service Unavailable', 503);
        }
        return respond(request);
      }));

      expect(find.text('Unavailable'), findsOneWidget);
      // Incomplete sets are not saved, so tomorrow (or a retry) tries again.
      expect(await PlanetService.loadToday(DateTime.now()), isNull);
    });

    testWidgets('a "The planets" hint scrolls down to the planets and then fades away', (tester) async {
      await pumpApp(tester, MockClient((request) async => respond(request)));

      final hint = find.byKey(const Key('scroll-hint'));
      expect(hint, findsOneWidget);
      double hintOpacity() => tester
          .widget<AnimatedOpacity>(find.ancestor(of: hint, matching: find.byType(AnimatedOpacity)).first)
          .opacity;
      expect(hintOpacity(), 1);

      final planetsTitle = find.text('The planets today');
      final before = tester.getTopLeft(planetsTitle).dy;
      await tester.tap(hint);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(tester.getTopLeft(planetsTitle).dy, lessThan(before), reason: 'scrolled toward the planets');
      expect(hintOpacity(), 0);
    });

    testWidgets('no scroll hint on the offline screen', (tester) async {
      await pumpApp(tester, MockClient((_) async => throw http.ClientException('offline')));
      final opacity = tester.widget<AnimatedOpacity>(
          find.ancestor(of: find.byKey(const Key('scroll-hint')), matching: find.byType(AnimatedOpacity)).first);
      expect(opacity.opacity, 0);
    });
  });
}

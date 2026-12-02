import 'package:flutter_test/flutter_test.dart';
import 'package:sidereal_sky/services/sky_note_service.dart';
import 'package:sidereal_sky/utils/astro_utils.dart';

/// Convert a tropical longitude to sidereal for [when].
double sid(double tropical, DateTime when) => (tropical - calculateLahiriAyanamsa(when) + 360) % 360;

/// Every headline that could be shown at [now] (today's and upcoming).
Set<String> headlines(DateTime now, double sunSid, double moonSid) {
  final (urgent, upcoming) = SkyNoteService.candidates(now: now, sunSidereal: sunSid, moonSidereal: moonSid);
  return {for (final n in [...urgent, ...upcoming]) n.headline};
}

/// Headlines shown over [days] days, moving the Sun and Moon realistically.
Set<String> shownOver(DateTime start, double sunSid, double moonSid, int days) => {
      for (var d = 0; d < days; d++)
        SkyNoteService.noteFor(
          now: start.add(Duration(days: d)),
          sunSidereal: (sunSid + 0.9856 * d) % 360,
          moonSidereal: (moonSid + 13.176 * d) % 360,
        ).headline,
    };

void main() {
  group('formatDegreeInSign', () {
    test('shows degrees and minutes within the sign', () {
      expect(formatDegreeInSign(224.6324), '14°38′');
      expect(formatDegreeInSign(0), '0°00′');
      expect(formatDegreeInSign(359.5), '29°30′');
    });

    test('never rounds up into the next sign', () {
      expect(formatDegreeInSign(29.9999), '29°59′');
    });
  });

  group('SkyNoteService', () {
    // Dec 2, 2026, around noon: Sun ≈ 250° tropical (≈ 225.8° sidereal, mid-Scorpio).
    final dec2 = DateTime(2026, 12, 2, 12);
    final sunDec2 = sid(250, dec2);
    // A Moon in the middle of a sign, well away from Full/New, so nothing is "today".
    final quietMoon = (sunDec2 + 100) % 360 - ((sunDec2 + 100) % 30) + 15;

    test('counts down to Yule and to the Sun entering sidereal Sagittarius', () {
      final notes = headlines(dec2, sunDec2, quietMoon);
      expect(notes, contains('20 days until Yule'));
      expect(notes, contains('The Sun enters sidereal Sagittarius in 14 days'));
    });

    test('reads as one sentence after the highlighted part', () {
      final (_, upcoming) = SkyNoteService.candidates(now: dec2, sunSidereal: sunDec2, moonSidereal: quietMoon);
      final yule = upcoming.firstWhere((n) => n.headline.endsWith('until Yule'));
      expect(yule.text, '20 days until Yule, the winter solstice, the longest night of the year.');
      final ingress = upcoming.firstWhere((n) => n.headline.startsWith('The Sun enters'));
      expect(ingress.text, startsWith('The Sun enters sidereal Sagittarius in 14 days. Most horoscopes'));
      expect(ingress.text, endsWith('.'));
    });

    test('explains how far ahead tropical horoscopes are', () {
      final (_, upcoming) = SkyNoteService.candidates(now: dec2, sunSidereal: sunDec2, moonSidereal: quietMoon);
      final ingress = upcoming.firstWhere((n) => n.headline.startsWith('The Sun enters'));
      expect(ingress.detail, contains('Nov 22'));
    });

    test('the Moon changing sign today takes priority', () {
      final moonNearEdge = (quietMoon - 15) + 29.5; // half a degree before the next sign
      final note = SkyNoteService.noteFor(now: dec2, sunSidereal: sunDec2, moonSidereal: moonNearEdge);
      expect(note.headline, startsWith('The Moon moves into'));
      expect(note.headline, contains(getAstrologySign(moonNearEdge + 1)));
    });

    test('a Full Moon tonight takes priority, with its sign', () {
      final fullMoon = (sunDec2 + 179.5) % 360;
      final note = SkyNoteService.noteFor(now: dec2, sunSidereal: sunDec2, moonSidereal: fullMoon);
      expect(note.headline, startsWith('Full Moon tonight in'));
    });

    test('says Happy Yule on the solstice', () {
      final yule = DateTime(2026, 12, 21, 9);
      final note = SkyNoteService.noteFor(now: yule, sunSidereal: sid(269.6, yule), moonSidereal: quietMoon);
      expect(note.headline, 'Happy Yule');
    });

    test('marks the Wheel of the Year cross-quarter days', () {
      final imbolc = DateTime(2027, 2, 1, 10);
      final sun = sid(312, imbolc);
      final moon = (sun + 100) % 360 - ((sun + 100) % 30) + 15;
      expect(SkyNoteService.noteFor(now: imbolc, sunSidereal: sun, moonSidereal: moon).headline, 'Today is Imbolc');
    });

    test('mentions an eclipse within two months', () {
      final dec20 = DateTime(2026, 12, 20, 12);
      expect(headlines(dec20, sid(268, dec20), quietMoon), contains('48 days until an annular solar eclipse'));
    });

    test('changes from day to day when nothing is happening today', () {
      expect(shownOver(dec2, sunDec2, quietMoon, 7).length, greaterThan(2));
    });
  });
}

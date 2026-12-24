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

  group('seasonMoment', () {
    test('matches Meeus example 27.a: June solstice 1962, 21:24 TD', () {
      final m = seasonMoment(1962, 1);
      expect(m.year, 1962);
      expect(m.month, 6);
      expect(m.day, 21);
      expect(m.hour * 60 + m.minute, closeTo(21 * 60 + 24, 3));
    });

    test('December 2026 solstice is Dec 21 around 20:50 UTC', () {
      final m = seasonMoment(2026, 3);
      expect(DateTime.utc(m.year, m.month, m.day), DateTime.utc(2026, 12, 21));
      expect(m.hour * 60 + m.minute, closeTo(20 * 60 + 50, 5));
    });

    test('2027 equinoxes and solstices land on the right days', () {
      expect(seasonMoment(2027, 0).day, 20); // March 20
      expect(seasonMoment(2027, 1).day, 21); // June 21
      expect(seasonMoment(2027, 2).day, 23); // September 23
      expect(seasonMoment(2027, 3).day, 22); // December 22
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
      expect(notes, contains('19 days until Yule')); // Dec 2 → Dec 21
      expect(notes, contains('The Sun enters sidereal Sagittarius in 14 days'));
    });

    test('reads as one sentence after the highlighted part', () {
      final (_, upcoming) = SkyNoteService.candidates(now: dec2, sunSidereal: sunDec2, moonSidereal: quietMoon);
      final yule = upcoming.firstWhere((n) => n.headline.endsWith('until Yule'));
      expect(yule.text, '19 days until Yule, the winter solstice, the longest night of the year.');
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

    // The Moon gains about 12.19° a day on the Sun: elongation for a Full
    // Moon [hours] away (negative = already past).
    double fullIn(double hours, double sun) => (sun + 180 - hours / 24 * 12.19 + 360) % 360;

    test('a Full Moon that peaked earlier this evening still says tonight', () {
      // Reported on Dec 23, 2026 at 11:40 PM: exact at 7:28 PM, the note
      // showed the eclipse countdown instead.
      final late = DateTime(2026, 12, 23, 23, 40);
      final sun = sid(271.9, late);
      final note = SkyNoteService.noteFor(now: late, sunSidereal: sun, moonSidereal: fullIn(-4.2, sun));
      expect(note.headline, startsWith('Full Moon tonight in'));
    });

    test('the Full Moon beats the Moon changing sign', () {
      final late = DateTime(2026, 12, 23, 23, 40);
      final sun = 29.7 + 240; // Moon (sun + 180) half a degree before a sign edge
      final note = SkyNoteService.noteFor(now: late, sunSidereal: sun, moonSidereal: fullIn(-1, sun));
      expect(note.headline, startsWith('Full Moon tonight in'));
    });

    test('the day after, while it still looks full, says so', () {
      final next = DateTime(2026, 12, 24, 15);
      final sun = sid(272.6, next);
      final note = SkyNoteService.noteFor(now: next, sunSidereal: sun, moonSidereal: fullIn(-20, sun));
      expect(note.headline, 'The Moon is still full tonight');
      expect(note.detail, contains('exactly full yesterday'));
    });

    test('a Full Moon tomorrow morning is "tomorrow", not "tonight"', () {
      final evening = DateTime(2026, 12, 22, 20);
      final sun = sid(270.9, evening);
      final (urgent, upcoming) = SkyNoteService.candidates(now: evening, sunSidereal: sun, moonSidereal: fullIn(14, sun));
      expect(urgent.map((n) => n.headline), isNot(contains(startsWith('Full Moon tonight'))));
      expect(upcoming.map((n) => n.headline), contains('Full Moon tomorrow'));
    });

    test('counts Yule by calendar day: 16 days from Dec 5', () {
      final dec5 = DateTime(2026, 12, 5, 13);
      expect(headlines(dec5, sid(253, dec5), quietMoon), contains('16 days until Yule'));
    });

    test('the day before Yule says "Yule is tomorrow", not a rotating note', () {
      final dec20 = DateTime(2026, 12, 20, 10, 12);
      final note = SkyNoteService.noteFor(now: dec20, sunSidereal: sid(268.7, dec20), moonSidereal: quietMoon);
      expect(note.headline, 'Yule is tomorrow');
      expect(note.text, 'Yule is tomorrow, the winter solstice, the longest night of the year.');
    });

    test('anything within 3 days beats the daily rotation, closest first', () {
      final dec18 = DateTime(2026, 12, 18, 12);
      final note = SkyNoteService.noteFor(now: dec18, sunSidereal: sid(266.6, dec18), moonSidereal: quietMoon);
      expect(note.headline, '3 days until Yule');
    });

    test('further-off events still rotate day to day', () {
      // A week of early December: mostly nothing within 3 days, so the note changes day to day.
      expect(shownOver(DateTime(2026, 12, 2, 12), sunDec2, quietMoon, 7).length, greaterThan(2));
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

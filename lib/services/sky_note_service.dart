import 'package:flutter/foundation.dart';
import 'dart:math' show cos, pi;
import 'package:intl/intl.dart';
import '../utils/astro_utils.dart';

/// The short daily note on the home screen.
/// Shown as one sentence: the [headline] (highlighted) followed by the
/// [detail]. Holidays and events read as "20 days until Yule, the winter
/// solstice…" ([appositive]); other notes as two sentences.
class SkyNote {
  final String headline;
  final String detail;
  final bool appositive;

  /// Calendar days until the event, for upcoming notes (null otherwise).
  final int? daysAway;

  const SkyNote(this.headline, this.detail, {this.appositive = false, this.daysAway});

  /// What follows the highlighted headline, punctuation included.
  String get rest {
    final d = detail.trim();
    final ended = d.endsWith('.') || d.endsWith('!') || d.endsWith('?') ? d : '$d.';
    return appositive ? ', $ended' : '. $ended';
  }

  /// The whole note as plain text.
  String get text => '$headline$rest';

  @override
  String toString() => text;
}

/// Average daily motions, in degrees. Good to within a few percent, which is
/// why notes say "about" and use day counts or parts of the day, not clock times.
const double _sunPerDay = 0.9856;
const double _moonPerDay = 13.176;
const double _moonVsSunPerDay = _moonPerDay - _sunPerDay; // 12.19

/// Degrees either side of opposition that the app labels "Full Moon"
/// (matches moonPhaseName).
const double _fullWindow = 12.2;

/// Notable dates that can't be derived from today's Sun and Moon.
class _FixedEvent {
  final DateTime date;
  final String name;
  final String detail;
  const _FixedEvent(this.date, this.name, this.detail);
}

final _fixedEvents = <_FixedEvent>[
  // Wheel of the Year cross-quarter days (traditional dates). The solstices
  // and equinoxes are calculated from the Sun instead.
  for (final year in [2026, 2027, 2028, 2029, 2030]) ...[
    _FixedEvent(DateTime(year, 2, 1), 'Imbolc', 'the first stirrings of spring, halfway from Yule to Ostara'),
    _FixedEvent(DateTime(year, 5, 1), 'Beltane', 'the height of spring, halfway from Ostara to Litha'),
    _FixedEvent(DateTime(year, 8, 1), 'Lughnasadh', 'the first harvest, halfway from Litha to Mabon'),
    _FixedEvent(DateTime(year, 10, 31), 'Samhain', 'when the veil is thin, halfway from Mabon to Yule'),
  ],
  // Eclipses. Verify against NASA before adding more (see SKY_EVENTS.md).
  _FixedEvent(DateTime(2027, 2, 6), 'an annular solar eclipse', 'a "ring of fire" eclipse, visible from parts of South America and Africa'),
  _FixedEvent(DateTime(2027, 8, 2), 'a total solar eclipse', 'one of the longest of the century, crossing southern Spain and North Africa'),
];

/// Solstices and equinoxes as Wheel of the Year holidays, keyed by the
/// Sun's tropical longitude (Northern Hemisphere names).
/// Wheel of the Year holidays at the solstices and equinoxes (Northern
/// Hemisphere names), by Meeus season index: 0 March, 1 June, 2 Sept, 3 Dec.
const _seasonalHolidays = [
  (3, 'Yule', 'the winter solstice, the longest night of the year'),
  (0, 'Ostara', 'the spring equinox, when day and night are equal'),
  (1, 'Litha', 'the summer solstice, the longest day of the year'),
  (2, 'Mabon', 'the autumn equinox, when day and night are equal again'),
];

/// The exact moment (UTC) of an equinox or solstice, accurate to about a
/// minute (Meeus, Astronomical Algorithms, ch. 27). [season]: 0 March
/// equinox, 1 June solstice, 2 September equinox, 3 December solstice.
DateTime seasonMoment(int year, int season) {
  final y = (year - 2000) / 1000.0;
  final double jde0 = switch (season) {
    0 => 2451623.80984 + 365242.37404 * y + 0.05169 * y * y - 0.00411 * y * y * y - 0.00057 * y * y * y * y,
    1 => 2451716.56767 + 365241.62603 * y + 0.00325 * y * y + 0.00888 * y * y * y - 0.00030 * y * y * y * y,
    2 => 2451810.21715 + 365242.01767 * y - 0.11575 * y * y + 0.00337 * y * y * y + 0.00078 * y * y * y * y,
    _ => 2451900.05952 + 365242.74049 * y - 0.06223 * y * y - 0.00823 * y * y * y + 0.00032 * y * y * y * y,
  };
  double rad(double d) => d * pi / 180;
  final t = (jde0 - 2451545.0) / 36525;
  final w = 35999.373 * t - 2.47;
  final dl = 1 + 0.0334 * cos(rad(w)) + 0.0007 * cos(rad(2 * w));
  const terms = [
    [485, 324.96, 1934.136], [203, 337.23, 32964.467], [199, 342.08, 20.186],
    [182, 27.85, 445267.112], [156, 73.14, 45036.886], [136, 171.52, 22518.443],
    [77, 222.54, 65928.934], [74, 296.72, 3034.906], [70, 243.58, 9037.513],
    [58, 119.81, 33718.147], [52, 297.17, 150.678], [50, 21.02, 2281.226],
    [45, 247.54, 29929.562], [44, 325.15, 31555.956], [29, 60.93, 4443.417],
    [18, 155.12, 67555.328], [17, 288.79, 4562.452], [16, 198.04, 62894.029],
    [14, 199.76, 31436.921], [12, 95.39, 14577.848], [12, 287.11, 31931.756],
    [12, 320.81, 34777.259], [9, 227.73, 1222.114], [8, 15.45, 16859.074],
  ];
  var sum = 0.0;
  for (final term in terms) {
    sum += term[0] * cos(rad(term[1] + term[2] * t));
  }
  final jde = jde0 + 0.00001 * sum / dl; // Terrestrial Time
  const deltaTSeconds = 70; // TT − UTC, close enough for this decade
  final ms = ((jde - 2440587.5) * 86400000).round() - deltaTSeconds * 1000;
  return DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
}

class SkyNoteService {
  /// Picks today's note from the current sky. Something happening today or
  /// tonight always wins; then anything in the next 3 days (closest first,
  /// e.g. "Yule is tomorrow"); otherwise the note rotates daily through
  /// upcoming events so there's something new to read each day.
  static SkyNote noteFor({
    required DateTime now,
    required double sunSidereal,
    required double moonSidereal,
  }) {
    final (urgent, upcoming) = candidates(now: now, sunSidereal: sunSidereal, moonSidereal: moonSidereal);
    if (urgent.isNotEmpty) return urgent.first;
    final soon = upcoming.where((n) => (n.daysAway ?? 99) <= 3).toList()
      ..sort((a, b) => a.daysAway!.compareTo(b.daysAway!));
    if (soon.isNotEmpty) return soon.first;
    if (upcoming.isEmpty) {
      return SkyNote('The Sun is in sidereal ${getAstrologySign(sunSidereal)}', 'Where it really is against the stars today.');
    }
    final today = DateTime(now.year, now.month, now.day);
    final dayOfYear = today.difference(DateTime(today.year)).inDays;
    return upcoming[dayOfYear % upcoming.length];
  }

  /// Every note that could be shown right now: things happening today
  /// ([urgent]) and things coming up soon ([upcoming]).
  @visibleForTesting
  static (List<SkyNote> urgent, List<SkyNote> upcoming) candidates({
    required DateTime now,
    required double sunSidereal,
    required double moonSidereal,
  }) {
    final today = DateTime(now.year, now.month, now.day);

    final urgent = <SkyNote>[];
    final upcoming = <SkyNote>[];

    // Full and New Moon, by the calendar day of the exact moment in the
    // viewer's time zone. The offset is signed (about ±14.8 days), so a Full
    // Moon that peaked a few hours ago still counts as tonight's.
    final elongation = (moonSidereal - sunSidereal + 360) % 360;
    final lunar = <SkyNote>[];
    for (final (target, name) in [(180.0, 'Full Moon'), (0.0, 'New Moon')]) {
      final offset = ((target - elongation + 540) % 360) - 180; // degrees, -180..180
      final days = offset / _moonVsSunPerDay;
      final moment = now.add(Duration(minutes: (days * 1440).round()));
      final sign = getAstrologySign((moonSidereal + days * _moonPerDay + 360) % 360);
      final away = _calendarDays(today, moment);
      if (away == 0) {
        lunar.add(SkyNote('$name tonight in $sign', name == 'Full Moon'
            ? 'The Moon is opposite the Sun, fully lit from end to end.'
            : 'The Moon sits between Earth and the Sun, dark and starting over.'));
      } else if (away == -1 && name == 'Full Moon' && offset.abs() <= _fullWindow) {
        // Peaked yesterday but still reads as a Full Moon in the app.
        lunar.add(SkyNote('The Moon is still full tonight',
            'It was exactly full yesterday in sidereal $sign, opposite the Sun.'));
      } else if (away >= 1 && days <= 7.5) {
        upcoming.add(SkyNote(away == 1 ? '$name tomorrow' : '$name in ${_days(away.toDouble())}',
            'It will be in sidereal $sign.', daysAway: away));
      }
    }
    urgent.addAll(lunar);

    // Moon changing sign in the next ~18 hours.
    final moonDeg = moonSidereal % 30;
    final hoursToMoonIngress = (30 - moonDeg) / _moonPerDay * 24;
    if (hoursToMoonIngress <= 18) {
      final nextSign = getAstrologySign((moonSidereal + 30 - moonDeg + 0.01) % 360);
      urgent.add(SkyNote(
        'The Moon moves into $nextSign ${_partOfDay(now, now.add(Duration(minutes: (hoursToMoonIngress * 60).round())))}',
        'It spends about two and a half days in each sidereal sign.',
      ));
    }

    // Sun entering the next sidereal sign. The Sun's speed varies by about
    // ±3% over the year (fastest in early January), so use today's speed and
    // count calendar days in the viewer's time zone.
    final sunDeg = sunSidereal % 30;
    final sunSpeed = _sunSpeedOn(now);
    final ingressAt = now.add(Duration(minutes: ((30 - sunDeg) / sunSpeed * 1440).round()));
    final daysToSunIngress = _calendarDays(today, ingressAt);
    final nextSunSign = getAstrologySign((sunSidereal + 30 - sunDeg + 0.01) % 360);
    final ayanamsaDays = calculateLahiriAyanamsa(now) / sunSpeed;
    final tropicalDate = DateFormat('MMM d').format(ingressAt.subtract(Duration(minutes: (ayanamsaDays * 1440).round())));
    if (daysToSunIngress == 0) {
      urgent.add(SkyNote('The Sun enters sidereal $nextSunSign today',
          'Most horoscopes moved to $nextSunSign around $tropicalDate. The stars say now.'));
    } else {
      upcoming.add(SkyNote(
          daysToSunIngress == 1
              ? 'The Sun enters sidereal $nextSunSign tomorrow'
              : 'The Sun enters sidereal $nextSunSign in ${_days(daysToSunIngress.toDouble())}',
          'Most horoscopes switched to $nextSunSign around $tropicalDate, about 24 days early.',
          daysAway: daysToSunIngress));
    }

    // Solstices and equinoxes, from the Sun's tropical position.
    for (final (season, name, detail) in _seasonalHolidays) {
      // Next occurrence, counted in calendar days in the viewer's time zone.
      var moment = seasonMoment(now.year, season).toLocal();
      if (DateTime(moment.year, moment.month, moment.day).isBefore(today)) {
        moment = seasonMoment(now.year + 1, season).toLocal();
      }
      final days = DateTime(moment.year, moment.month, moment.day).difference(today).inDays;
      if (days == 0) {
        urgent.insert(0, SkyNote('Happy $name', detail, appositive: true));
      } else if (days <= 45) {
        upcoming.add(SkyNote(days == 1 ? '$name is tomorrow' : '${_days(days.toDouble())} until $name', detail,
            appositive: true, daysAway: days));
      }
    }

    // Fixed-date holidays and eclipses.
    for (final e in _fixedEvents) {
      final days = e.date.difference(today).inDays;
      if (days == 0) {
        final headline = e.name.startsWith(RegExp('[a-z]')) ? '${_capitalize(e.name)} today' : 'Today is ${e.name}';
        urgent.insert(0, SkyNote(headline, e.detail, appositive: true));
      } else if (days > 0 && days <= 60) {
        upcoming.add(SkyNote(days == 1 ? '${_capitalize(e.name)} is tomorrow' : '${_days(days.toDouble())} until ${e.name}',
            e.detail, appositive: true, daysAway: days));
      }
    }

    return (urgent, upcoming);
  }

  /// Whole calendar days from [today] (local midnight) to [when]'s local date.
  static int _calendarDays(DateTime today, DateTime when) {
    final w = when.toLocal();
    return DateTime(w.year, w.month, w.day).difference(today).inDays;
  }

  /// The Sun's apparent speed in degrees per day on [when]: about 1.019 in
  /// early January (Earth nearest the Sun), 0.953 in early July.
  static double _sunSpeedOn(DateTime when) {
    final jd = when.toUtc().millisecondsSinceEpoch / 86400000.0 + 2440587.5;
    final meanAnomaly = (357.529 + 0.98560028 * (jd - 2451545.0)) * pi / 180;
    return _sunPerDay * (1 + 0.0334 * cos(meanAnomaly));
  }

  static String _days(double days) {
    final n = days.round();
    if (n <= 1) return '1 day';
    return '$n days';
  }

  static String _partOfDay(DateTime now, DateTime when) {
    final sameDay = when.year == now.year && when.month == now.month && when.day == now.day;
    final h = when.hour;
    final part = h < 5 ? 'overnight' : h < 12 ? 'this morning' : h < 17 ? 'this afternoon' : 'this evening';
    if (sameDay) return part == 'overnight' ? 'early this morning' : part;
    if (h < 5) return 'overnight';
    return part.replaceFirst('this ', 'tomorrow ');
  }

  static String _capitalize(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

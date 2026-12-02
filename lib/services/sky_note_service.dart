import 'package:flutter/foundation.dart';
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
  const SkyNote(this.headline, this.detail, {this.appositive = false});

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
const _seasonalHolidays = [
  (270.0, 'Yule', 'the winter solstice, the longest night of the year'),
  (0.0, 'Ostara', 'the spring equinox, when day and night are equal'),
  (90.0, 'Litha', 'the summer solstice, the longest day of the year'),
  (180.0, 'Mabon', 'the autumn equinox, when day and night are equal again'),
];

class SkyNoteService {
  /// Picks today's note from the current sky. Something happening today or
  /// tonight always wins; otherwise the note rotates daily through upcoming
  /// events so there's something new to read each day.
  static SkyNote noteFor({
    required DateTime now,
    required double sunSidereal,
    required double moonSidereal,
  }) {
    final (urgent, upcoming) = candidates(now: now, sunSidereal: sunSidereal, moonSidereal: moonSidereal);
    if (urgent.isNotEmpty) return urgent.first;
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
    final ayanamsa = calculateLahiriAyanamsa(now);
    final sunTropical = (sunSidereal + ayanamsa) % 360;

    final urgent = <SkyNote>[];
    final upcoming = <SkyNote>[];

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

    // Next Full and New Moon.
    final elongation = (moonSidereal - sunSidereal + 360) % 360;
    for (final (target, name) in [(180.0, 'Full Moon'), (0.0, 'New Moon')]) {
      final days = ((target - elongation + 360) % 360) / _moonVsSunPerDay;
      final sign = getAstrologySign((moonSidereal + days * _moonPerDay) % 360);
      if (days < 1) {
        urgent.add(SkyNote('$name tonight in $sign', name == 'Full Moon'
            ? 'The Moon is opposite the Sun, fully lit from end to end.'
            : 'The Moon sits between Earth and the Sun, dark and starting over.'));
      } else if (days <= 7.5) {
        upcoming.add(SkyNote('$name in ${_days(days)}', 'It will be in sidereal $sign.'));
      }
    }

    // Sun entering the next sidereal sign.
    final sunDeg = sunSidereal % 30;
    final daysToSunIngress = (30 - sunDeg) / _sunPerDay;
    final nextSunSign = getAstrologySign((sunSidereal + 30 - sunDeg + 0.01) % 360);
    final tropicalDate = DateFormat('MMM d').format(today.add(Duration(days: (daysToSunIngress - 24.2 / _sunPerDay).round())));
    if (daysToSunIngress < 1) {
      urgent.add(SkyNote('The Sun enters sidereal $nextSunSign today',
          'Most horoscopes moved to $nextSunSign around $tropicalDate. The stars say now.'));
    } else {
      upcoming.add(SkyNote('The Sun enters sidereal $nextSunSign in ${_days(daysToSunIngress)}',
          'Most horoscopes switched to $nextSunSign around $tropicalDate, about 24 days early.'));
    }

    // Solstices and equinoxes, from the Sun's tropical position.
    for (final (longitude, name, detail) in _seasonalHolidays) {
      final days = ((longitude - sunTropical + 360) % 360) / _sunPerDay;
      if (days < 1) {
        urgent.add(SkyNote('Happy $name', detail, appositive: true));
      } else if (days <= 45) {
        upcoming.add(SkyNote('${_days(days)} until $name', detail, appositive: true));
      }
    }

    // Fixed-date holidays and eclipses.
    for (final e in _fixedEvents) {
      final days = e.date.difference(today).inDays;
      if (days == 0) {
        final headline = e.name.startsWith(RegExp('[a-z]')) ? '${_capitalize(e.name)} today' : 'Today is ${e.name}';
        urgent.add(SkyNote(headline, e.detail, appositive: true));
      } else if (days > 0 && days <= 60) {
        upcoming.add(SkyNote('${_days(days.toDouble())} until ${e.name}', e.detail, appositive: true));
      }
    }

    return (urgent, upcoming);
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

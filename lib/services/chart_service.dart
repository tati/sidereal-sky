import 'package:intl/intl.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../utils/astro_utils.dart';
import '../utils/moon_phase.dart';
import 'astro_service.dart';
import 'birth_info_service.dart';
import 'models/chart_result.dart';
import 'planet_service.dart';

class ChartException implements Exception {
  final String message;
  const ChartException(this.message);
  @override
  String toString() => message;
}

/// The birth moment worked out in the birth city's time zone.
class BirthMoment {
  /// The exact moment of birth, or null when the time is unknown.
  final DateTime? utc;

  /// Start and end of the birth day in the birth city, as UTC instants.
  final DateTime dayStartUtc, dayEndUtc;

  final tz.Location location;

  /// Set when the entered time fell in a daylight-saving gap or overlap.
  final String? note;

  const BirthMoment({
    required this.utc,
    required this.dayStartUtc,
    required this.dayEndUtc,
    required this.location,
    this.note,
  });
}

/// Sun and Moon first (they matter most), then the planets in order.
const Map<String, String> chartBodies = {
  'Sun': '10',
  'Moon': '301',
  ...planetCommands,
};

class ChartService {
  static bool _tzReady = false;

  static void ensureTimeZones() {
    if (_tzReady) return;
    tzdata.initializeTimeZones();
    _tzReady = true;
  }

  /// Converts the entered wall-clock birth time to UTC using the birth city's
  /// historical time zone rules (including past daylight-saving changes).
  static BirthMoment resolve(BirthInfo info) {
    final city = info.city;
    if (city == null) throw const ChartException('Birth city is missing.');
    ensureTimeZones();

    final tz.Location loc;
    try {
      loc = tz.getLocation(city.timeZone);
    } catch (_) {
      throw ChartException("Couldn't find the time zone for ${city.displayName}.");
    }

    final dayStart = tz.TZDateTime(loc, info.year, info.month, info.day);
    final dayEnd = tz.TZDateTime(loc, info.year, info.month, info.day + 1);

    if (!info.timeKnown) {
      return BirthMoment(
        utc: null,
        dayStartUtc: dayStart.toUtc(),
        dayEndUtc: dayEnd.toUtc(),
        location: loc,
      );
    }

    final h = info.hour!, m = info.minute!;
    final local = tz.TZDateTime(loc, info.year, info.month, info.day, h, m);
    String? note;
    String fmt(DateTime t) => DateFormat.jm().format(t);
    if (local.hour != h || local.minute != m) {
      // The clocks jumped forward over this time; the package moved it ahead.
      note = '${fmt(DateTime(2000, 1, 1, h, m))} didn\'t exist in ${city.name} that day '
          '(clocks sprang forward for daylight saving), so we used ${fmt(DateTime(2000, 1, 1, local.hour, local.minute))}.';
    } else {
      final anHourLater = tz.TZDateTime.from(local.toUtc().add(const Duration(hours: 1)), loc);
      if (anHourLater.hour == h && anHourLater.minute == m && anHourLater.day == local.day) {
        note = '${fmt(DateTime(2000, 1, 1, h, m))} happened twice in ${city.name} that day '
            '(clocks fell back). We used the first one.';
      }
    }

    return BirthMoment(
      utc: local.toUtc(),
      dayStartUtc: dayStart.toUtc(),
      dayEndUtc: dayEnd.toUtc(),
      location: loc,
      note: note,
    );
  }

  /// Calculates a birth chart. [onBody] is called as each body arrives so the
  /// screen can fill in progressively. Throws [ChartException] if the Sun or
  /// Moon can't be fetched; planets NASA can't return are left out.
  static Future<ChartResult> calculate(
    BirthInfo info, {
    void Function(String name, BodyPosition position)? onBody,
  }) async {
    final moment = resolve(info);

    Future<BodyPosition?> fetch(String command) => moment.utc != null
        ? _exactPosition(command, moment.utc!)
        : _dayRangePosition(command, moment);

    final bodies = <String, BodyPosition>{};
    final core = await Future.wait([fetch(chartBodies['Sun']!), fetch(chartBodies['Moon']!)]);
    if (core[0] == null || core[1] == null) {
      throw const ChartException('Could not calculate chart. Check your connection and try again.');
    }
    bodies['Sun'] = core[0]!;
    bodies['Moon'] = core[1]!;
    onBody?.call('Sun', bodies['Sun']!);
    onBody?.call('Moon', bodies['Moon']!);

    for (final name in planetCommands.keys) {
      final pos = await fetch(planetCommands[name]!);
      if (pos != null) {
        bodies[name] = pos;
        onBody?.call(name, pos);
      }
    }

    return ChartResult(
      bodies: bodies,
      moonPhase: moonPhaseFor(bodies['Sun']!, bodies['Moon']!).name,
      rising: risingFor(info),
      timeNote: moment.note,
    );
  }

  /// The exact Moon phase from the Sun's and Moon's positions, using the
  /// Moon's latitude and both distances when we have them. (The ayanamsa
  /// cancels out, so sidereal longitudes work as well as tropical.)
  static MoonPhase moonPhaseFor(BodyPosition sun, BodyPosition moon) => MoonPhase.fromEcliptic(
        sunLongitude: sun.longitude,
        moonLongitude: moon.longitude,
        sunLatitude: sun.latitude,
        moonLatitude: moon.latitude,
        sunDistance: sun.distance,
        moonDistance: moon.distance,
      );

  /// The Rising sign, calculated on the device (no NASA request). Null when
  /// the birth time is unknown or the birth place is too near a pole.
  static BodyPosition? risingFor(BirthInfo info) {
    if (!info.timeKnown || info.city == null) return null;
    final moment = resolve(info);
    final asc = siderealAscendant(moment.utc!, info.city!.latitude, info.city!.longitude);
    return asc == null ? null : BodyPosition(longitude: asc);
  }

  static String _fmt(DateTime d) => '${d.toUtc().toIso8601String().split('.').first}Z';

  /// Sidereal position at an exact moment.
  static Future<BodyPosition?> _exactPosition(String command, DateTime utc) async {
    final raw = await AstroService.fetchAstroData(
      startDate: _fmt(utc),
      endDate: _fmt(utc.add(const Duration(minutes: 1))),
      stepSize: '1m',
      command: command,
    );
    final data = AstroService.parseAstroData(raw);
    if (data.isEmpty) return null;
    final d = data.first;
    return BodyPosition(
      longitude: adjustToSidereal(d.longitude, calculateLahiriAyanamsa(utc)) % 360,
      latitude: d.latitude,
      distance: d.range,
    );
  }

  /// Position across the whole birth day, for an unknown birth time. One NASA
  /// request returns both the start and end of the day.
  static Future<BodyPosition?> _dayRangePosition(String command, BirthMoment moment) async {
    final minutes = moment.dayEndUtc.difference(moment.dayStartUtc).inMinutes;
    final raw = await AstroService.fetchAstroData(
      startDate: _fmt(moment.dayStartUtc),
      endDate: _fmt(moment.dayEndUtc),
      stepSize: '${minutes}m',
      command: command,
    );
    final data = AstroService.parseAstroData(raw);
    if (data.length < 2) return null;
    final start = adjustToSidereal(data.first.longitude, calculateLahiriAyanamsa(moment.dayStartUtc)) % 360;
    final end = adjustToSidereal(data.last.longitude, calculateLahiriAyanamsa(moment.dayEndUtc)) % 360;
    final p = positionOverDay(start, end, moment.dayStartUtc, moment.dayEndUtc, moment.location);
    // Midday latitude and distance, to go with the midday longitude.
    return BodyPosition(
      longitude: p.longitude,
      latitude: (data.first.latitude + data.last.latitude) / 2,
      distance: (data.first.range + data.last.range) / 2,
      approximate: p.approximate,
      fromSign: p.fromSign,
      toSign: p.toSign,
      changedAt: p.changedAt,
    );
  }

  /// Summarizes a body's movement over the birth day: its midday position,
  /// and if it crossed into a new sign, which signs and roughly when (by
  /// linear interpolation, accurate to minutes for the Moon).
  static BodyPosition positionOverDay(
    double startLon,
    double endLon,
    DateTime startUtc,
    DateTime endUtc,
    tz.Location location,
  ) {
    // Signed movement in (-180, 180]: negative means retrograde.
    final delta = ((endLon - startLon + 540) % 360) - 180;
    final mid = (startLon + delta / 2 + 360) % 360;

    final fromSign = getAstrologySign(startLon);
    final toSign = getAstrologySign(endLon);
    if (fromSign == toSign || delta == 0) {
      return BodyPosition(longitude: mid, approximate: true);
    }

    final boundary = delta > 0
        ? ((startLon / 30).floor() + 1) * 30.0
        : (startLon / 30).floor() * 30.0;
    final fraction = ((boundary - startLon).abs() / delta.abs()).clamp(0.0, 1.0);
    final span = endUtc.difference(startUtc);
    final crossUtc = startUtc.add(Duration(milliseconds: (span.inMilliseconds * fraction).round()));
    final local = tz.TZDateTime.from(crossUtc, location);

    return BodyPosition(
      longitude: mid,
      approximate: true,
      fromSign: fromSign,
      toSign: toSign,
      changedAt: DateTime(local.year, local.month, local.day, local.hour, local.minute),
    );
  }
}

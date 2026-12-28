import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

/// When a recording went on air, as the station's clock in India showed it.
/// The same everywhere, whatever the phone's time zone.
@immutable
class BroadcastTime {
  const BroadcastTime(this.wallClock, {required this.hasTime});

  /// Reads `2019-03-16T09:00`, or `2019-03-16` when the time isn't known.
  /// Null for anything else, including days that don't exist.
  static BroadcastTime? tryParse(Object? value) {
    if (value is! String) return null;
    final match = _format.firstMatch(value.trim());
    if (match == null) return null;
    int part(int group) => int.parse(match.group(group) ?? '0');
    final (month, day, hour, minute) = (part(2), part(3), part(4), part(5));
    if (hour > 23 || minute > 59) return null;
    final wallClock = DateTime.utc(part(1), month, day, hour, minute);
    // DateTime turns 31 February into 3 March.
    if (wallClock.month != month || wallClock.day != day) return null;
    return BroadcastTime(wallClock, hasTime: match.group(4) != null);
  }

  static final _format = RegExp(
    r'^(\d{4})-(\d{2})-(\d{2})(?:T(\d{2}):(\d{2})(?::\d{2})?)?$',
  );

  /// India's date and time held as a UTC value, so formatting never shifts
  /// it. Not a moment to compare with the phone's clock.
  final DateTime wallClock;

  /// False when only the date is known.
  final bool hasTime;

  /// The date and time in India now, held as [wallClock] is.
  static DateTime now() =>
      clock.now().toUtc().add(const Duration(hours: 5, minutes: 30));

  /// How many days ago it was in India; 0 is today.
  int get daysAgo {
    DateTime day(DateTime time) =>
        DateTime.utc(time.year, time.month, time.day);
    return day(now()).difference(day(wallClock)).inDays;
  }

  String toJson() =>
      wallClock.toIso8601String().substring(0, hasTime ? 16 : 10);
}

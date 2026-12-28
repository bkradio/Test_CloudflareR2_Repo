import 'dart:collection';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

/// The app's only way to log (check.sh rule H4). See
/// docs/harness/observability.md for how to read the output.
///
/// Each event is one structured line, `[area] what key=value …`, for example
/// `[audio] state connecting→playing url=hi`. Lines go to `dart:developer`
/// (DevTools Logging view, IDE debug console) and to [recent], the last
/// [capacity] lines, which tests read.
///
/// **Release builds log nothing** (PHASE1_SRS NFR-15). Never log personal
/// data (C-2): no URLs, device names, IDs, tokens or times of day.
class AppLog {
  const AppLog(this.area);

  /// Short name of the part of the app, e.g. `audio`, `sleep`.
  final String area;

  /// How many recent lines are kept in memory.
  static const capacity = 200;

  static final _recent = ListQueue<String>(capacity);

  /// The last [capacity] lines, oldest first. Empty in release builds.
  static List<String> get recent => List.unmodifiable(_recent);

  @visibleForTesting
  static void clearForTest() => _recent.clear();

  /// Records [what] happened, with optional [fields] in the order given.
  void event(String what, [Map<String, Object> fields = const {}]) {
    if (kReleaseMode) return;
    final line = StringBuffer('[$area] $what');
    fields.forEach((key, value) => line.write(' $key=$value'));
    final text = line.toString();
    if (_recent.length == capacity) _recent.removeFirst();
    _recent.addLast(text);
    developer.log(text, name: 'radiomadhuban.$area');
  }
}

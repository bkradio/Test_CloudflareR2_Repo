import 'package:flutter/foundation.dart';

import 'package:radiomadhuban/domain/models/bucket_json.dart';
import 'package:radiomadhuban/domain/models/episode.dart';

/// One of the station's programs, or an album: what its recordings share.
///
/// Only [id] and [name] are required.
@immutable
class Program {
  const Program({
    required this.id,
    required this.name,
    this.nameHindi,
    this.isAlbum = false,
    this.group,
    this.rj,
    this.broadcastTime,
    this.days = const [],
    this.topic,
    this.since,
    this.artwork,
    this.description,
  });

  /// Reads one entry of `programs`, or of `albums`. Throws [FormatException] if a required
  /// field is missing or the artwork leaves the bucket.
  factory Program.fromJson(Object? json, {bool isAlbum = false}) {
    if (json is! Map) throw const FormatException('program is not an object');
    return Program(
      id: requiredText(json, 'id'),
      name: requiredText(json, 'name'),
      nameHindi: optionalText(json['nameHindi']),
      isAlbum: isAlbum,
      group: optionalText(json['group']),
      rj: optionalText(json['rj']),
      broadcastTime: _time(json['broadcastTime']),
      days: _days(json['days']),
      topic: optionalText(json['topic']),
      since: _year(json['since']),
      artwork: optionalBucketPath(json['artwork']),
      description: optionalText(json['description']),
    );
  }

  /// A program the catalogue doesn't list, known only from the text in a
  /// recording's `programme` field.
  Program.named(String name) : this(id: 'name:${keyOf(name)}', name: name);

  /// Recordings that name no program. The screen gives it its name.
  static const other = Program(id: 'other:', name: '');

  /// Never changes, even if the name does: recordings refer to it.
  final String id;
  final String name;

  /// [name] in Hindi letters, so that a search in Hindi finds it.
  final String? nameHindi;

  /// An album is a folder of files, listed apart from the programs. The app
  /// calls it a podcast.
  final bool isAlbum;

  /// Unlike [id], never the same for a program and an album.
  String get key => isAlbum ? 'album:$id' : id;

  /// The heading it is listed under, such as `Weekdays`.
  final String? group;

  /// The usual RJ, or a podcast's host. A recording can name another.
  final String? rj;

  /// The usual time in India, on a date that means nothing.
  final DateTime? broadcastTime;

  /// The weekdays it is on air, Monday (1) to Sunday (7), as the station
  /// lists them. Screens use [airDays].
  final List<int> days;

  /// Such as `Health`: groups programs and podcasts in the search.
  final String? topic;

  /// The year it was first on air.
  final int? since;

  /// Path of the picture inside the bucket.
  final String? artwork;
  final String? description;

  /// [days], or the days its [group] stands for. Empty when not known.
  List<int> get airDays => days.isNotEmpty
      ? days
      : switch (keyOf(group ?? '')) {
          'weekdays' => const [1, 2, 3, 4, 5],
          'weekends' => const [6, 7],
          _ => const [],
        };

  /// On air most days of the week, not once or twice.
  bool get isDaily => airDays.length > 3;

  bool get isOther => id == other.id;

  /// [name] for comparing: spaces around it and capitals don't matter.
  static String keyOf(String name) => name.trim().toLowerCase();

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'nameHindi': ?nameHindi,
    'group': ?group,
    'rj': ?rj,
    'broadcastTime': ?broadcastTime?.toIso8601String().substring(11, 16),
    if (days.isNotEmpty) 'days': days,
    'topic': ?topic,
    'since': ?since,
    'artwork': ?artwork,
    'description': ?description,
  };

  static List<int> _days(Object? value) => value is! List
      ? const []
      : ({
          for (final day in value)
            if (day is int && day >= 1 && day <= 7) day,
        }.toList()..sort());

  static int? _year(Object? value) =>
      value is int && value > 1900 && value < 2200 ? value : null;

  static DateTime? _time(Object? value) {
    if (value is! String) return null;
    final match = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$').firstMatch(value);
    if (match == null) return null;
    return DateTime.utc(2000, 1, 1, int.parse(match[1]!), int.parse(match[2]!));
  }
}

/// A program and its recordings, newest first.
@immutable
class ProgramRecordings {
  const ProgramRecordings(this.program, this.episodes);

  final Program program;
  final List<Episode> episodes;

  /// The years it has recordings from, the latest first.
  List<int> get years =>
      {for (final episode in episodes) ?episode.broadcastAt?.wallClock.year}
          .toList()
        ..sort((a, b) => b.compareTo(a));

  List<Episode> inYear(int year) => [
    for (final episode in episodes)
      if (episode.broadcastAt?.wallClock.year == year) episode,
  ];
}

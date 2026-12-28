import 'package:flutter/foundation.dart';

import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/program.dart';

/// Everything in `catalog.json`, in the station's order.
@immutable
class EpisodeCatalog {
  const EpisodeCatalog(
    this.episodes, {
    this.programs = const [],
    this.albums = const [],
    this.skipped = 0,
  });

  /// Reads the whole file. Throws [FormatException] if it isn't a version
  /// [supportedVersion] catalogue.
  ///
  /// One broken or repeated entry is left out and counted in [skipped], so a
  /// single typing mistake never hides every other recording.
  factory EpisodeCatalog.fromJson(Object? json) {
    if (json is! Map || json['episodes'] is! List) {
      throw const FormatException('expected {"version": 1, "episodes": […]}');
    }
    if (json['version'] != supportedVersion) {
      throw FormatException('unsupported version', json['version']);
    }
    final (programs, brokenPrograms) = _programs(json['programs']);
    final (albums, brokenAlbums) = _programs(json['albums'], isAlbum: true);
    final entries = json['episodes'] as List<Object?>;
    final byId = <String, Episode>{};
    for (final entry in entries) {
      try {
        final episode = Episode.fromJson(entry);
        byId.putIfAbsent(episode.id, () => episode);
      } on FormatException {
        // Counted below.
      }
    }
    return EpisodeCatalog(
      List.unmodifiable(byId.values),
      programs: programs,
      albums: albums,
      skipped: entries.length - byId.length + brokenPrograms + brokenAlbums,
    );
  }

  /// The good entries of a `programs` or `albums` list, and how many were
  /// broken or repeated.
  static (List<Program>, int) _programs(Object? json, {bool isAlbum = false}) {
    if (json is! List) return (const [], 0);
    final byId = <String, Program>{};
    for (final entry in json) {
      try {
        final program = Program.fromJson(entry, isAlbum: isAlbum);
        byId.putIfAbsent(program.id, () => program);
      } on FormatException {
        // Counted below.
      }
    }
    return (List.unmodifiable(byId.values), json.length - byId.length);
  }

  /// Raise only for a change old apps can't read. New optional fields and
  /// new lists don't need it.
  static const supportedVersion = 1;

  /// As written in the file. Screens use [byProgram] and
  /// [byAlbum].
  final List<Episode> episodes;

  /// Empty in a catalogue from before programs were listed.
  final List<Program> programs;

  /// Folders of files, apart from the programs.
  final List<Program> albums;

  /// How many entries were left out.
  final int skipped;

  /// Every program with its recordings, newest first and with the program's
  /// RJ and picture filled in. Listed programs come first, in the station's
  /// order; then those only named by a recording; then [Program.other],
  /// for recordings in no album either.
  List<ProgramRecordings> byProgram() {
    final byId = {for (final program in programs) program.id: program};
    final byName = <String, Program>{};
    for (final program in programs) {
      byName.putIfAbsent(Program.keyOf(program.name), () => program);
    }
    final found = <Program, List<Episode>>{
      for (final program in programs) program: [],
    };
    final albumIds = {for (final album in albums) album.id};
    final others = <Episode>[];
    for (final episode in episodes) {
      final name = episode.programme;
      final program =
          byId[episode.programId] ??
          (name == null
              ? null
              : byName.putIfAbsent(
                  Program.keyOf(name),
                  () => Program.named(name),
                ));
      if (program == null) {
        if (!albumIds.contains(episode.albumId)) {
          others.add(episode.within(Program.other));
        }
      } else {
        (found[program] ??= []).add(episode.within(program));
      }
    }
    return [
      for (final MapEntry(key: program, value: episodes) in found.entries)
        ProgramRecordings(program, newestFirst(episodes)),
      if (others.isNotEmpty)
        ProgramRecordings(Program.other, newestFirst(others)),
    ];
  }

  /// Every album with its files: by number, lowest first, then those without
  /// one in the station's order.
  List<ProgramRecordings> byAlbum() {
    final found = <String, List<Episode>>{
      for (final album in albums) album.id: [],
    };
    for (final episode in episodes) {
      found[episode.albumId]?.add(episode);
    }
    return [
      for (final album in albums)
        ProgramRecordings(album, [
          for (final episode in _byNumber(found[album.id]!))
            episode.within(album),
        ]),
    ];
  }

  /// The programs on air on [day], Monday (1) to Sunday (7), by their time;
  /// those without a time last. With hours given, only those that start in
  /// them ("Heard it on the radio?").
  List<ProgramRecordings> airingOn(
    int day, {
    int fromHour = 0,
    int toHour = 24,
  }) {
    final wholeDay = fromHour == 0 && toHour == 24;
    int minute(ProgramRecordings recordings) =>
        switch (recordings.program.broadcastTime) {
          null => 24 * 60,
          final time => time.hour * 60 + time.minute,
        };
    final found = [
      for (final recordings in byProgram())
        if (recordings.program.airDays.contains(day))
          if (recordings.program.broadcastTime?.hour case final hour
              when wholeDay ||
                  hour != null && hour >= fromHour && hour < toHour)
            recordings,
    ];
    final order = {for (final (i, one) in found.indexed) one: i};
    return found..sort((a, b) {
      final byTime = minute(a).compareTo(minute(b));
      return byTime != 0 ? byTime : order[a]!.compareTo(order[b]!);
    });
  }

  /// The programs, then the albums, of each topic, in the order the station
  /// first names them.
  List<({String topic, List<ProgramRecordings> programs})> byTopic() {
    final found =
        <String, ({String topic, List<ProgramRecordings> programs})>{};
    for (final recordings in [...byProgram(), ...byAlbum()]) {
      final topic = recordings.program.topic;
      if (topic == null) continue;
      found
          .putIfAbsent(Program.keyOf(topic), () => (topic: topic, programs: []))
          .programs
          .add(recordings);
    }
    return [...found.values];
  }

  /// The program or album with this [Program.key].
  ProgramRecordings? withKey(String key) {
    for (final recordings in [...byProgram(), ...byAlbum()]) {
      if (recordings.program.key == key) return recordings;
    }
    return null;
  }

  /// The programs, then the albums, whose [Program.key] is in [keys].
  List<ProgramRecordings> withKeys(Set<String> keys) => [
    if (keys.isNotEmpty)
      for (final recordings in [...byProgram(), ...byAlbum()])
        if (keys.contains(recordings.program.key)) recordings,
  ];

  /// The recordings of all [programs] together, newest first. One that is in
  /// both a program and an album comes once.
  List<Episode> latestOf(List<ProgramRecordings> programs) {
    final byId = <String, Episode>{};
    for (final recordings in programs) {
      for (final episode in recordings.episodes) {
        byId.putIfAbsent(episode.id, () => episode);
      }
    }
    return newestFirst([...byId.values]);
  }

  /// Every recording by id, as its program shows it, or its album if it has
  /// no program.
  Map<String, Episode> byId() => {
    for (final recordings in [...byAlbum(), ...byProgram()])
      for (final episode in recordings.episodes) episode.id: episode,
  };

  static List<Episode> _byNumber(List<Episode> episodes) => [
    ...episodes.where((episode) => episode.number != null).toList()
      ..sort((a, b) => a.number!.compareTo(b.number!)),
    ...episodes.where((episode) => episode.number == null),
  ];

  /// [episodes], newest first. Without a date comes last. On the same date the higher episode number
  /// comes first, and without numbers the station's order stays.
  static List<Episode> newestFirst(List<Episode> episodes) {
    final order = {for (final (i, e) in episodes.indexed) e: i};
    return [...episodes]..sort((a, b) {
      final (timeA, timeB) = (a.broadcastAt, b.broadcastAt);
      final byDate = switch ((timeA, timeB)) {
        (null, null) => 0,
        (null, _) => 1,
        (_, null) => -1,
        _ => timeB!.wallClock.compareTo(timeA!.wallClock),
      };
      if (byDate != 0) return byDate;
      final byNumber = (b.number ?? 0).compareTo(a.number ?? 0);
      return byNumber != 0 ? byNumber : order[a]!.compareTo(order[b]!);
    });
  }

  Map<String, Object> toJson() => {
    'version': supportedVersion,
    if (programs.isNotEmpty)
      'programs': [for (final program in programs) program.toJson()],
    if (albums.isNotEmpty)
      'albums': [for (final album in albums) album.toJson()],
    'episodes': [for (final episode in episodes) episode.toJson()],
  };
}

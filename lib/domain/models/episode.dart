import 'package:flutter/foundation.dart';

import 'package:radiomadhuban/domain/models/broadcast_time.dart';
import 'package:radiomadhuban/domain/models/bucket_json.dart';
import 'package:radiomadhuban/domain/models/program.dart';

/// What a recording is.
enum EpisodeKind { audio, video }

/// One recording in the catalogue (the main app's OND-01 to OND-20 call
/// these episodes).
///
/// Only [id], [title] and [file] are required. The rest is null until the
/// station adds it to `catalog.json`.
@immutable
class Episode {
  const Episode({
    required this.id,
    required this.title,
    required this.file,
    this.kind = EpisodeKind.audio,
    this.sizeBytes,
    this.programId,
    this.albumId,
    this.programme,
    this.rj,
    this.number,
    this.guest,
    this.description,
    this.broadcastAt,
    this.duration,
    this.artwork,
    this.downloadable = true,
  });

  /// Reads one entry of `episodes`. Throws [FormatException] if a required
  /// field is missing or a path leaves the bucket.
  factory Episode.fromJson(Object? json) {
    if (json is! Map) throw const FormatException('episode is not an object');
    final seconds = _positiveInt(json['durationSeconds']);
    return Episode(
      id: requiredText(json, 'id'),
      title: requiredText(json, 'title'),
      file: bucketPath(requiredText(json, 'file')),
      kind: switch (json['kind']) {
        null || 'audio' => EpisodeKind.audio,
        'video' => EpisodeKind.video,
        final other => throw FormatException('unknown kind', other),
      },
      sizeBytes: _positiveInt(json['sizeBytes']),
      programId: optionalText(json['programId']),
      albumId: optionalText(json['albumId']),
      programme: optionalText(json['programme']),
      rj: optionalText(json['rj']),
      number: _positiveInt(json['number']),
      guest: optionalText(json['guest']),
      description: optionalText(json['description']),
      // The first catalogue called it `date`.
      broadcastAt:
          BroadcastTime.tryParse(json['broadcastAt']) ??
          BroadcastTime.tryParse(json['date']),
      duration: seconds == null ? null : Duration(seconds: seconds),
      artwork: optionalBucketPath(json['artwork']),
      // Only a missing field means yes. Anything unclear means no, because
      // downloads depend on music rights.
      downloadable:
          json['downloadable'] == null || json['downloadable'] == true,
    );
  }

  /// Never changes, even if the title or file does: downloads and albums
  /// refer to it.
  final String id;
  final String title;

  /// Path inside the bucket, e.g. `audio/yuva-manch/2026-12-01.mp3`.
  final String file;
  final EpisodeKind kind;
  final int? sizeBytes;

  /// The [Program] it belongs to.
  final String? programId;

  /// The album whose folder it is in.
  final String? albumId;

  /// The program's name. From the catalogue only when it lists no programs.
  final String? programme;
  final String? rj;

  /// Its place in the program, from 1.
  final int? number;

  /// Several names are separated by commas.
  final String? guest;
  final String? description;
  final BroadcastTime? broadcastAt;
  final Duration? duration;

  /// Path of the artwork inside the bucket.
  final String? artwork;

  /// False when the station has not cleared it for download.
  final bool downloadable;

  /// This recording with what it doesn't say itself taken from [program],
  /// which may be an album.
  Episode within(Program program) => Episode(
    id: id,
    title: title,
    file: file,
    kind: kind,
    sizeBytes: sizeBytes,
    programId: program.isAlbum ? programId : program.id,
    albumId: albumId,
    programme: program.isOther ? null : program.name,
    rj: rj ?? program.rj,
    number: number,
    guest: guest,
    description: description,
    broadcastAt: broadcastAt,
    duration: duration,
    artwork: artwork ?? program.artwork,
    downloadable: downloadable,
  );

  /// The `Program.key` of the program it is in, or else of its album.
  String? get programKey =>
      programId ?? (albumId == null ? null : 'album:$albumId');

  Map<String, Object> toJson() => {
    'id': id,
    'title': title,
    'kind': kind.name,
    'file': file,
    'sizeBytes': ?sizeBytes,
    'programId': ?programId,
    'albumId': ?albumId,
    'programme': ?programme,
    'rj': ?rj,
    'number': ?number,
    'guest': ?guest,
    'description': ?description,
    'broadcastAt': ?broadcastAt?.toJson(),
    'durationSeconds': ?duration?.inSeconds,
    'artwork': ?artwork,
    'downloadable': downloadable,
  };

  static int? _positiveInt(Object? value) =>
      value is num && value.isFinite && value > 0 ? value.round() : null;
}

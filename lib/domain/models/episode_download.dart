import 'package:flutter/foundation.dart';

import 'package:radiomadhuban/domain/models/episode.dart';

/// Where a recording's download has got to. A recording that was never
/// downloaded has no [EpisodeDownload] at all.
enum DownloadStatus {
  /// In the queue, or no network yet.
  waiting,

  /// On mobile data, and the listener hasn't allowed it for this recording.
  waitingForWifi,
  running,

  /// On the phone, and plays offline.
  downloaded,
  failed;

  bool get isActive => switch (this) {
    waiting || waitingForWifi || running => true,
    downloaded || failed => false,
  };
}

@immutable
class EpisodeDownload {
  const EpisodeDownload(
    this.status, {
    this.progress,
    this.file,
    this.sizeBytes,
    this.episode,
    this.artwork,
  });

  final DownloadStatus status;

  /// 0 to 1, or null while unknown.
  final double? progress;

  /// The recording on the phone; only when [DownloadStatus.downloaded].
  final Uri? file;

  /// The size of [file].
  final int? sizeBytes;

  /// Its details as they were when it was downloaded. Null for one
  /// downloaded before the app kept them.
  final Episode? episode;

  /// Its picture on the phone, if that was saved.
  final Uri? artwork;
}

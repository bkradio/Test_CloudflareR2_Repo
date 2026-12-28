import 'package:flutter/foundation.dart';

import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/episode_download.dart';
import 'package:radiomadhuban/domain/models/storage_limit.dart';

/// Recordings kept on the phone, as the rest of the app sees them. The real
/// one is `EpisodeDownloadController`; tests use a fake.
abstract interface class EpisodeDownloadService {
  /// By episode id. No entry means not downloaded.
  ValueListenable<Map<String, EpisodeDownload>> get downloads;

  /// Whether new downloads wait for Wi-Fi.
  ValueListenable<bool> get wifiOnly;

  /// Turning it off also lets downloads that are waiting for Wi-Fi go on.
  /// Turning it on leaves those already started as they are.
  Future<void> setWifiOnly(bool value);

  /// How much space downloads may take. Lowering it deletes nothing.
  ValueListenable<StorageLimit> get storageLimit;
  Future<void> setStorageLimit(StorageLimit limit);

  /// Finds what is already on the phone and picks up unfinished downloads.
  /// Call once, when the app starts.
  Future<void> start();

  /// Keeps [episode]'s details and the picture at [artwork] with it.
  /// False, and nothing starts, if [storageLimit] leaves no room for it.
  Future<bool> download(Episode episode, Uri url, {Uri? artwork});

  /// Lets this one download use mobile data, whatever [wifiOnly] says.
  Future<void> useMobileData(Episode episode);
  Future<void> cancel(Episode episode);

  /// Removes the recording and its details from the phone.
  Future<void> delete(Episode episode);
}

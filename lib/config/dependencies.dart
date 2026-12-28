import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:radiomadhuban/data/repositories/episode_download_repository.dart';
import 'package:radiomadhuban/data/repositories/episode_player_repository.dart';
import 'package:radiomadhuban/data/repositories/episode_repository.dart';
import 'package:radiomadhuban/data/repositories/episode_share_repository.dart';
import 'package:radiomadhuban/data/repositories/episode_video_repository.dart';
import 'package:radiomadhuban/data/repositories/library_repository.dart';
import 'package:radiomadhuban/data/services/audio/episode_audio_service.dart';
import 'package:radiomadhuban/data/services/downloads/episode_download_service.dart';
import 'package:radiomadhuban/data/services/episodes/r2_catalog_source.dart';
import 'package:radiomadhuban/data/services/episodes/sample_catalog_source.dart';
import 'package:radiomadhuban/data/services/episodes/saved_catalog_store.dart';
import 'package:radiomadhuban/data/services/share/share_service.dart';
import 'package:radiomadhuban/data/services/video/episode_video_service.dart';
import 'package:radiomadhuban/ui/core/video_surface.dart';

/// The one place services and repositories are created and handed down.
/// `main.dart` passes the real services and bucket address; tests pass fakes, and [episodes] built on fakes.
Widget withDependencies({
  required EpisodeAudioService audio,
  required EpisodeDownloadService downloads,
  required EpisodeVideoService video,
  EpisodeRepository? episodes,
  ShareService? share,
  required Uri? baseUrl,
  required Widget child,
}) {
  return MultiProvider(
    providers: [
      Provider<EpisodeRepository>(
        create: (_) => episodes ?? _episodeRepository(baseUrl),
      ),
      Provider<EpisodePlayerRepository>(
        create: (_) => EpisodePlayerRepository(audio, baseUrl: baseUrl),
      ),
      Provider<EpisodeDownloadRepository>(
        create: (_) => EpisodeDownloadRepository(downloads, baseUrl: baseUrl),
      ),
      Provider<EpisodeVideoRepository>(
        create: (_) => EpisodeVideoRepository(video, baseUrl: baseUrl),
      ),
      Provider<LibraryRepository>(create: (_) => LibraryRepository()..load()),
      Provider<EpisodeShareRepository>(
        create: (_) =>
            EpisodeShareRepository(share ?? ShareService(), baseUrl: baseUrl),
      ),
      Provider<VideoSurface>(create: (_) => VideoSurface(video.buildSurface)),
    ],
    child: child,
  );
}

EpisodeRepository _episodeRepository(Uri? baseUrl) {
  return baseUrl == null
      ? EpisodeRepository(SampleCatalogSource(), isSample: true)
      : EpisodeRepository(
          R2CatalogSource(baseUrl),
          saved: SavedCatalogStore(),
          baseUrl: baseUrl,
        );
}

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:radiomadhuban/app.dart';
import 'package:radiomadhuban/config/dependencies.dart';
import 'package:radiomadhuban/config/media_config.dart';
import 'package:radiomadhuban/data/services/audio/episode_audio_handler.dart';
import 'package:radiomadhuban/data/services/downloads/background_download_engine.dart';
import 'package:radiomadhuban/data/services/downloads/episode_download_controller.dart';
import 'package:radiomadhuban/data/services/video/video_player_episode_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final audio = await EpisodeAudioHandler.start();
  final downloads = EpisodeDownloadController(BackgroundDownloadEngine());
  unawaited(downloads.start());
  runApp(
    withDependencies(
      audio: audio,
      downloads: downloads,
      video: VideoPlayerEpisodeService(),
      baseUrl: MediaConfig.baseUrl,
      child: const App(),
    ),
  );
}

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:radiomadhuban/data/repositories/episode_download_repository.dart';
import 'package:radiomadhuban/data/repositories/episode_player_repository.dart';
import 'package:radiomadhuban/data/repositories/episode_repository.dart';
import 'package:radiomadhuban/data/repositories/episode_share_repository.dart';
import 'package:radiomadhuban/data/repositories/episode_video_repository.dart';
import 'package:radiomadhuban/data/repositories/library_repository.dart';
import 'package:radiomadhuban/routing/routes.dart';
import 'package:radiomadhuban/ui/core/video_surface.dart';
import 'package:radiomadhuban/ui/programs/view_models/downloads_view_model.dart';
import 'package:radiomadhuban/ui/programs/view_models/episode_downloads_view_model.dart';
import 'package:radiomadhuban/ui/programs/view_models/episode_player_view_model.dart';
import 'package:radiomadhuban/ui/programs/view_models/episode_video_view_model.dart';
import 'package:radiomadhuban/ui/programs/view_models/library_view_model.dart';
import 'package:radiomadhuban/ui/programs/view_models/program_view_model.dart';
import 'package:radiomadhuban/ui/programs/view_models/programs_view_model.dart';
import 'package:radiomadhuban/ui/programs/view_models/search_view_model.dart';
import 'package:radiomadhuban/ui/programs/widgets/downloads_screen.dart';
import 'package:radiomadhuban/ui/programs/widgets/episode_player_bar.dart';
import 'package:radiomadhuban/ui/programs/widgets/library_screen.dart';
import 'package:radiomadhuban/ui/programs/widgets/program_screen.dart';
import 'package:radiomadhuban/ui/programs/widgets/programs_screen.dart';
import 'package:radiomadhuban/ui/programs/widgets/search_screen.dart';
import 'package:radiomadhuban/ui/programs/widgets/video_screen.dart';

/// The route table. Each route builds its screen's ViewModels, so screens
/// only ever see their ViewModels, never a repository.
GoRouter buildRouter() {
  return GoRouter(
    initialLocation: Routes.programs,
    routes: [
      GoRoute(
        path: Routes.programs,
        builder: (context, state) => _withPlayer(
          (context) =>
              ProgramsViewModel(episodes: context.read<EpisodeRepository>()),
          Consumer3<
            ProgramsViewModel,
            EpisodePlayerViewModel,
            EpisodeDownloadsViewModel
          >(
            builder: (context, viewModel, player, downloads, _) =>
                ProgramsScreen(
                  viewModel: viewModel,
                  onOpen: (program) =>
                      context.go(Routes.programPath(program.key)),
                  onOpenSearch: () => context.go(Routes.searchPath),
                  onOpenLibrary: () => context.go(Routes.libraryPath),
                  onOpenDownloads: () => context.go(Routes.downloadsPath),
                  playerBar: _playerBar(
                    player,
                    downloads,
                    () => context.push(Routes.downloadsPath),
                  ),
                ),
          ),
        ),
        routes: [
          GoRoute(
            path: Routes.program,
            builder: (context, state) {
              final programKey = state.pathParameters['programKey']!;
              return _withPlayer(
                (context) => ProgramViewModel(
                  episodes: context.read<EpisodeRepository>(),
                  library: context.read<LibraryRepository>(),
                  programKey: programKey,
                ),
                Consumer3<
                  ProgramViewModel,
                  EpisodePlayerViewModel,
                  EpisodeDownloadsViewModel
                >(
                  builder: (context, viewModel, player, downloads, _) =>
                      ProgramScreen(
                        viewModel: viewModel,
                        player: player,
                        downloads: downloads,
                        onOpenDownloads: () =>
                            context.push(Routes.downloadsPath),
                        // On top, so Back also returns to My library.
                        onOpenVideo: (episode) => context.push(
                          Routes.videoPath(programKey, episode.id),
                        ),
                        playerBar: _playerBar(
                          player,
                          downloads,
                          () => context.push(Routes.downloadsPath),
                        ),
                      ),
                ),
              );
            },
            routes: [
              GoRoute(
                path: Routes.video,
                builder: (context, state) => _video(state),
              ),
            ],
          ),
          GoRoute(
            path: Routes.library,
            builder: (context, state) => _withPlayer(
              (context) => LibraryViewModel(
                library: context.read<LibraryRepository>(),
                episodes: context.read<EpisodeRepository>(),
                player: context.read<EpisodePlayerRepository>(),
              ),
              Consumer3<
                LibraryViewModel,
                EpisodePlayerViewModel,
                EpisodeDownloadsViewModel
              >(
                builder: (context, viewModel, player, downloads, _) =>
                    LibraryScreen(
                      viewModel: viewModel,
                      player: player,
                      downloads: downloads,
                      onOpen: (program) =>
                          context.push(Routes.programPath(program.key)),
                      onOpenVideo: (episode) =>
                          context.go(Routes.libraryVideoPath(episode.id)),
                      onOpenDownloads: () => context.push(Routes.downloadsPath),
                      playerBar: _playerBar(
                        player,
                        downloads,
                        () => context.push(Routes.downloadsPath),
                      ),
                    ),
              ),
            ),
            routes: [
              GoRoute(
                path: Routes.libraryVideo,
                builder: (context, state) => _video(state),
              ),
            ],
          ),
          GoRoute(
            path: Routes.search,
            builder: (context, state) => _withPlayer(
              (context) => SearchViewModel(
                episodes: context.read<EpisodeRepository>(),
                library: context.read<LibraryRepository>(),
                downloads: context.read<EpisodeDownloadRepository>(),
              ),
              Consumer3<
                SearchViewModel,
                EpisodePlayerViewModel,
                EpisodeDownloadsViewModel
              >(
                builder: (context, viewModel, player, downloads, _) =>
                    SearchScreen(
                      viewModel: viewModel,
                      player: player,
                      onOpen: (program) =>
                          context.push(Routes.programPath(program.key)),
                      onOpenVideo: (episode) =>
                          context.go(Routes.searchVideoPath(episode.id)),
                      playerBar: _playerBar(
                        player,
                        downloads,
                        () => context.push(Routes.downloadsPath),
                      ),
                    ),
              ),
            ),
            routes: [
              GoRoute(
                path: Routes.searchVideo,
                builder: (context, state) => _video(state),
              ),
            ],
          ),
          GoRoute(
            path: Routes.downloads,
            builder: (context, state) => _withPlayer(
              (context) => DownloadsViewModel(
                downloads: context.read<EpisodeDownloadRepository>(),
                episodes: context.read<EpisodeRepository>(),
              ),
              Consumer3<
                DownloadsViewModel,
                EpisodePlayerViewModel,
                EpisodeDownloadsViewModel
              >(
                builder: (context, viewModel, player, downloads, _) =>
                    DownloadsScreen(
                      viewModel: viewModel,
                      player: player,
                      downloads: downloads,
                      onOpenVideo: (episode) =>
                          context.go(Routes.downloadedVideoPath(episode.id)),
                      playerBar: _playerBar(player, downloads, null),
                    ),
              ),
            ),
            routes: [
              GoRoute(
                path: Routes.downloadedVideo,
                builder: (context, state) => _video(state),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

/// The video page, below a program, My library, Search or Downloads.
Widget _video(GoRouterState state) {
  return ChangeNotifierProvider(
    create: (context) => EpisodeVideoViewModel(
      episodes: context.read<EpisodeRepository>(),
      downloads: context.read<EpisodeDownloadRepository>(),
      player: context.read<EpisodePlayerRepository>(),
      video: context.read<EpisodeVideoRepository>(),
      programKey: state.pathParameters['programKey'],
      episodeId: state.pathParameters['episodeId']!,
    ),
    child: Consumer<EpisodeVideoViewModel>(
      builder: (context, viewModel, _) => VideoScreen(
        viewModel: viewModel,
        surface: context.read<VideoSurface>(),
      ),
    ),
  );
}

/// [screen] with the ViewModel [create] makes, and those of the player at the bottom.
Widget _withPlayer<T extends ChangeNotifier>(Create<T> create, Widget screen) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<T>(create: create),
      ChangeNotifierProvider(
        create: (context) => EpisodePlayerViewModel(
          player: context.read<EpisodePlayerRepository>(),
          downloads: context.read<EpisodeDownloadRepository>(),
          library: context.read<LibraryRepository>(),
          share: context.read<EpisodeShareRepository>(),
        ),
      ),
      ChangeNotifierProvider(
        create: (context) => EpisodeDownloadsViewModel(
          downloads: context.read<EpisodeDownloadRepository>(),
          player: context.read<EpisodePlayerRepository>(),
          episodes: context.read<EpisodeRepository>(),
        ),
      ),
    ],
    child: screen,
  );
}

/// Null until a recording is chosen.
Widget? _playerBar(
  EpisodePlayerViewModel player,
  EpisodeDownloadsViewModel downloads,
  VoidCallback? onOpenDownloads,
) => switch (player.playback) {
  null => null,
  final playback => EpisodePlayerBar(
    viewModel: player,
    downloads: downloads,
    playback: playback,
    onOpenDownloads: onOpenDownloads,
  ),
};

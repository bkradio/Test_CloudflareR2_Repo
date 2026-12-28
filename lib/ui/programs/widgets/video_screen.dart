import 'package:material_ui/material_ui.dart';

import 'package:radiomadhuban/domain/models/episode_playback.dart';
import 'package:radiomadhuban/l10n/generated/app_localizations.dart';
import 'package:radiomadhuban/ui/core/theme/app_theme.dart';
import 'package:radiomadhuban/ui/core/video_surface.dart';
import 'package:radiomadhuban/ui/programs/view_models/episode_video_view_model.dart';
import 'package:radiomadhuban/ui/programs/widgets/play_button.dart';
import 'package:radiomadhuban/ui/programs/widgets/seek_bar.dart';

/// Plays one video. Turned sideways, the video gets the whole screen and a
/// tap shows or hides the controls.
class VideoScreen extends StatefulWidget {
  const VideoScreen({
    super.key,
    required this.viewModel,
    required this.surface,
  });

  final EpisodeVideoViewModel viewModel;
  final VideoSurface surface;

  @override
  State<VideoScreen> createState() => _VideoScreenState();
}

class _VideoScreenState extends State<VideoScreen> {
  bool _showControls = true;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final viewModel = widget.viewModel;
    final episode = viewModel.episode;
    if (episode == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(l10n.programsEmpty, style: AppTheme.message)),
      );
    }
    final failed = viewModel.playback?.status == EpisodeStatus.failed;
    final video = AspectRatio(
      aspectRatio: viewModel.aspectRatio,
      child: ColoredBox(color: Colors.black, child: widget.surface.build()),
    );
    if (MediaQuery.orientationOf(context) == Orientation.landscape) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Semantics(
              button: true,
              label: l10n.videoControls,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _showControls = !_showControls),
                child: Center(child: video),
              ),
            ),
            if (_showControls || failed) ...[
              const SafeArea(
                child: Align(
                  alignment: Alignment.topLeft,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: BackButton(),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: ColoredBox(
                  color: Colors.white,
                  child: SafeArea(
                    top: false,
                    child: _controls(l10n, failed: failed),
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }
    final who = [?episode.programme, ?episode.rj];
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Column(
          children: [
            Flexible(flex: 2, child: Center(heightFactor: 1, child: video)),
            _controls(l10n, failed: failed),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(episode.title, style: AppTheme.programTitle),
                  if (who.isNotEmpty)
                    Text(who.join(' · '), style: AppTheme.episodeDetail),
                  if (episode.number case final number?)
                    Text(
                      l10n.episodeNumber(number),
                      style: AppTheme.episodeDetail,
                    ),
                  if (episode.guest case final guest?)
                    Text(
                      l10n.episodeGuest(guest),
                      style: AppTheme.episodeDetail,
                    ),
                  if (episode.description case final description?)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(description, style: AppTheme.episodeDetail),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _controls(AppLocalizations l10n, {required bool failed}) {
    final viewModel = widget.viewModel;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 16, 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (failed) Text(l10n.playFailed, style: AppTheme.playerError),
          Row(
            children: [
              PlayButton(
                status: viewModel.playback?.status,
                onPressed: viewModel.toggle,
              ),
              Expanded(
                child: SeekBar(
                  position: viewModel.position,
                  duration: viewModel.playback?.duration,
                  onSeek: viewModel.seek,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

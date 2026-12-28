import 'package:material_ui/material_ui.dart';

import 'package:radiomadhuban/domain/models/episode_playback.dart';
import 'package:radiomadhuban/l10n/generated/app_localizations.dart';

/// Play or Pause, with a ring around it while the recording loads.
class PlayButton extends StatelessWidget {
  const PlayButton({super.key, required this.status, required this.onPressed});

  /// Null for a recording that isn't the chosen one.
  final EpisodeStatus? status;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pause = status?.wantsAudio ?? false;
    return Stack(
      alignment: Alignment.center,
      children: [
        if (status == EpisodeStatus.loading)
          const SizedBox.square(
            dimension: 40,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        IconButton(
          onPressed: onPressed,
          tooltip: pause ? l10n.pause : l10n.play,
          color: Theme.of(context).colorScheme.primary,
          icon: Icon(pause ? Icons.pause : Icons.play_arrow),
        ),
      ],
    );
  }
}

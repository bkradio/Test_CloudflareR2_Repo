import 'package:material_ui/material_ui.dart';

import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/storage_limit.dart';
import 'package:radiomadhuban/l10n/generated/app_localizations.dart';
import 'package:radiomadhuban/ui/core/formatting/episode_text.dart';
import 'package:radiomadhuban/ui/core/theme/app_theme.dart';
import 'package:radiomadhuban/ui/programs/view_models/downloads_view_model.dart';
import 'package:radiomadhuban/ui/programs/view_models/episode_downloads_view_model.dart';
import 'package:radiomadhuban/ui/programs/view_models/episode_player_view_model.dart';
import 'package:radiomadhuban/ui/programs/widgets/download_button.dart';
import 'package:radiomadhuban/ui/programs/widgets/episode_row.dart';
import 'package:radiomadhuban/ui/programs/widgets/kind_chips.dart';
import 'package:radiomadhuban/ui/programs/widgets/storage_limit_text.dart';

/// The recordings on this phone, the space they take, and the settings.
class DownloadsScreen extends StatelessWidget {
  const DownloadsScreen({
    super.key,
    required this.viewModel,
    required this.player,
    required this.downloads,
    required this.onOpenVideo,
    required this.playerBar,
  });

  final DownloadsViewModel viewModel;
  final EpisodePlayerViewModel player;
  final EpisodeDownloadsViewModel downloads;
  final ValueChanged<Episode> onOpenVideo;

  /// Null until a recording is chosen.
  final Widget? playerBar;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final entries = viewModel.entries;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.downloadsTitle)),
      bottomNavigationBar: playerBar,
      body: SafeArea(
        child: ListView.separated(
          itemCount: entries.length + 1,
          separatorBuilder: (_, _) =>
              const Divider(height: 1, color: AppTheme.divider),
          itemBuilder: (_, index) =>
              index == 0 ? _header(l10n) : _row(l10n, entries[index - 1]),
        ),
      ),
    );
  }

  Widget _header(AppLocalizations l10n) {
    final (:count, :bytes) = viewModel.stored;
    final limit = viewModel.storageLimit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          value: viewModel.wifiOnly,
          onChanged: viewModel.setWifiOnly,
          title: Text(l10n.downloadsWifiOnly, style: AppTheme.episodeTitle),
          subtitle: Text(
            l10n.downloadsWifiOnlyHint,
            style: AppTheme.episodeDetail,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            children: [
              Text(l10n.downloadsLimit, style: AppTheme.episodeTitle),
              DropdownButton<StorageLimit>(
                value: limit,
                onChanged: (chosen) => viewModel.setStorageLimit(chosen!),
                items: [
                  for (final option in StorageLimit.values)
                    DropdownMenuItem(
                      value: option,
                      child: Text(storageLimitText(l10n, option)),
                    ),
                ],
              ),
            ],
          ),
        ),
        if (count > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                Text(
                  l10n.downloadsStorage(
                    count,
                    megabytesText(bytes),
                    storageLimitText(l10n, limit),
                  ),
                  style: AppTheme.episodeNote,
                ),
                // The text above says the same to a screen reader.
                ExcludeSemantics(
                  child: LinearProgressIndicator(
                    value: (bytes / limit.bytes).clamp(0, 1),
                  ),
                ),
              ],
            ),
          ),
        if (viewModel.offersKinds)
          KindChips(chosen: viewModel.kind, onChoose: viewModel.choose),
        if (viewModel.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              l10n.downloadsEmpty,
              style: AppTheme.message,
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }

  Widget _row(AppLocalizations l10n, DownloadEntry entry) {
    final episode =
        entry.episode ??
        Episode(id: entry.id, title: l10n.downloadUnknown, file: '');
    return EpisodeRow(
      key: ValueKey(entry.id),
      episode: episode,
      artwork: entry.artwork,
      programme: episode.programme,
      sizeBytes: entry.download.sizeBytes,
      status: player.statusOf(episode),
      onToggle: !player.canPlay
          ? null
          : episode.kind == EpisodeKind.video
          ? () => onOpenVideo(episode)
          : () => player.toggle(episode),
      download: entry.download,
      onUseMobileData: () => downloads.useMobileData(episode),
      downloadButton: DownloadButton(
        viewModel: downloads,
        episode: episode,
        deleteIcon: Icons.delete_outline,
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/episode_download.dart';
import 'package:radiomadhuban/l10n/generated/app_localizations.dart';
import 'package:radiomadhuban/ui/programs/view_models/episode_downloads_view_model.dart';
import 'package:radiomadhuban/ui/programs/widgets/storage_limit_text.dart';

/// Download, then Cancel inside a progress ring, then Delete.
class DownloadButton extends StatelessWidget {
  const DownloadButton({
    super.key,
    required this.viewModel,
    required this.episode,
    this.deleteIcon = Icons.download_done,
    this.onOpenDownloads,
  });

  final EpisodeDownloadsViewModel viewModel;
  final Episode episode;

  /// Shown once it is downloaded.
  final IconData deleteIcon;

  /// Offered when downloads are full. Null on the Downloads screen itself.
  final VoidCallback? onOpenDownloads;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final download = viewModel.downloadOf(episode);
    final status = download?.status;
    void onDownload() => _download(context);
    void onCancel() => viewModel.cancel(episode);
    void onDelete() => _confirmDelete(context);
    final (icon, label, onPressed) = switch (status) {
      null => (Icons.download_outlined, l10n.download, onDownload),
      DownloadStatus.failed => (Icons.refresh, l10n.downloadAgain, onDownload),
      DownloadStatus.downloaded => (deleteIcon, l10n.downloadDelete, onDelete),
      DownloadStatus.waiting ||
      DownloadStatus.waitingForWifi ||
      DownloadStatus.running => (Icons.close, l10n.downloadCancel, onCancel),
    };
    return Stack(
      alignment: Alignment.center,
      children: [
        if (status?.isActive ?? false)
          SizedBox.square(
            dimension: 40,
            child: CircularProgressIndicator(
              // Still while it waits for Wi-Fi: nothing is moving.
              value: status == DownloadStatus.waitingForWifi
                  ? 0
                  : download?.progress,
              strokeWidth: 2,
              backgroundColor: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
        IconButton(
          onPressed: onPressed,
          tooltip: label,
          color: Theme.of(context).colorScheme.primary,
          icon: Icon(icon),
        ),
      ],
    );
  }

  Future<void> _download(BuildContext context) async {
    if (await viewModel.download(episode) || !context.mounted) return;
    final l10n = AppLocalizations.of(context);
    final onOpenDownloads = this.onOpenDownloads;
    final open = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.downloadsFullTitle),
        content: Text(
          l10n.downloadsFullBody(
            episode.title,
            storageLimitText(l10n, viewModel.storageLimit),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.ok),
          ),
          if (onOpenDownloads != null)
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.downloadsOpen),
            ),
        ],
      ),
    );
    if (open ?? false) onOpenDownloads?.call();
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.downloadDeleteTitle),
        content: Text(
          viewModel.isListed(episode)
              ? l10n.downloadDeleteBody(episode.title)
              : l10n.downloadDeleteBodyUnlisted(episode.title),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.keep),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed ?? false) await viewModel.delete(episode);
  }
}

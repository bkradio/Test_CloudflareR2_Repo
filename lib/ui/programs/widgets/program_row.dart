import 'package:material_ui/material_ui.dart';

import 'package:radiomadhuban/domain/models/program.dart';
import 'package:radiomadhuban/l10n/generated/app_localizations.dart';
import 'package:radiomadhuban/ui/core/theme/app_theme.dart';
import 'package:radiomadhuban/ui/programs/widgets/artwork.dart';

/// One program or album in a list.
class ProgramRow extends StatelessWidget {
  const ProgramRow({
    super.key,
    required this.recordings,
    required this.artwork,
    required this.onTap,
  });

  final ProgramRecordings recordings;
  final Uri? artwork;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ProgramRecordings(:program, :episodes) = recordings;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          spacing: 16,
          children: [
            Artwork(
              url: artwork,
              size: program.isAlbum ? 56 : 72,
              icon: program.isAlbum ? Icons.folder : Icons.radio,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(
                    program.isOther ? l10n.programOther : program.name,
                    style: AppTheme.episodeTitle,
                  ),
                  if (program.rj case final rj?)
                    Text(rj, style: AppTheme.episodeDetail),
                  Text(
                    l10n.recordingCount(episodes.length),
                    style: AppTheme.episodeDetail,
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppTheme.grey),
          ],
        ),
      ),
    );
  }
}

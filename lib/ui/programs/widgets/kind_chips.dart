import 'package:material_ui/material_ui.dart';

import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/l10n/generated/app_localizations.dart';

/// All, Audio or Video.
class KindChips extends StatelessWidget {
  const KindChips({super.key, required this.chosen, required this.onChoose});

  /// Null for all.
  final EpisodeKind? chosen;
  final ValueChanged<EpisodeKind?> onChoose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Wrap(
        spacing: 8,
        children: [
          for (final (kind, label) in [
            (null, l10n.kindAll),
            (EpisodeKind.audio, l10n.audio),
            (EpisodeKind.video, l10n.video),
          ])
            ChoiceChip(
              label: Text(label),
              selected: chosen == kind,
              onSelected: (_) => onChoose(kind),
            ),
        ],
      ),
    );
  }
}

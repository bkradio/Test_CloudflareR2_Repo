import 'package:material_ui/material_ui.dart';

import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/program.dart';
import 'package:radiomadhuban/domain/search/catalog_search.dart';
import 'package:radiomadhuban/l10n/generated/app_localizations.dart';
import 'package:radiomadhuban/ui/core/theme/app_theme.dart';
import 'package:radiomadhuban/ui/programs/view_models/episode_player_view_model.dart';
import 'package:radiomadhuban/ui/programs/view_models/search_view_model.dart';
import 'package:radiomadhuban/ui/programs/widgets/episode_row.dart';
import 'package:radiomadhuban/ui/programs/widgets/program_row.dart';

/// A plain page to try the search. The main app has its own design.
class SearchScreen extends StatefulWidget {
  const SearchScreen({
    super.key,
    required this.viewModel,
    required this.player,
    required this.onOpen,
    required this.onOpenVideo,
    required this.playerBar,
  });

  final SearchViewModel viewModel;
  final EpisodePlayerViewModel player;
  final ValueChanged<Program> onOpen;
  final ValueChanged<Episode> onOpenVideo;

  /// Null until a recording is chosen.
  final Widget? playerBar;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final _text = TextEditingController(text: widget.viewModel.query);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _type(String text) {
    _text.text = text;
    widget.viewModel.query = text;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final viewModel = widget.viewModel;
    final results = viewModel.results;
    final (:programs, :episodes) = viewModel.resultsIn(viewModel.scope);
    final top = [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: TextField(
          controller: _text,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: (text) => viewModel.query = text,
          onSubmitted: (_) => viewModel.remember(),
          decoration: InputDecoration(
            hintText: l10n.searchHint,
            suffixIcon: viewModel.query.isEmpty
                ? null
                : IconButton(
                    onPressed: () => _type(''),
                    tooltip: l10n.searchClear,
                    icon: const Icon(Icons.close),
                  ),
          ),
        ),
      ),
      if (results == null)
        _recent(l10n)
      else ...[
        _chips([
          for (final (scope, name) in [
            (SearchScope.programs, l10n.programsTitle),
            (SearchScope.podcasts, l10n.albumsTitle),
            (SearchScope.library, l10n.libraryTitle),
          ])
            ChoiceChip(
              label: Text(l10n.searchScope(name, viewModel.countIn(scope))),
              selected: scope == viewModel.scope,
              onSelected: (_) => viewModel.scope = scope,
            ),
        ]),
        if (programs.isEmpty && episodes.isEmpty)
          _note(l10n.searchNothing)
        else if (results.isClose)
          _note(l10n.searchClose),
      ],
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l10n.searchTitle)),
      bottomNavigationBar: widget.playerBar,
      body: SafeArea(
        child: ListView.builder(
          itemCount: top.length + programs.length + episodes.length,
          itemBuilder: (_, index) {
            if (index < top.length) return top[index];
            final place = index - top.length;
            return place < programs.length
                ? _program(l10n, programs[place])
                : _episode(l10n, episodes[place - programs.length]);
          },
        ),
      ),
    );
  }

  Widget _recent(AppLocalizations l10n) {
    final recent = widget.viewModel.recent;
    return _chips([
      for (final text in recent)
        ActionChip(label: Text(text), onPressed: () => _type(text)),
      if (recent.isNotEmpty)
        TextButton(
          onPressed: widget.viewModel.clearRecent,
          child: Text(l10n.searchForget),
        ),
    ]);
  }

  Widget _chips(List<Widget> chips) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Wrap(spacing: 8, children: chips),
  );

  Widget _note(String text) => Padding(
    padding: const EdgeInsets.all(16),
    child: Text(text, style: AppTheme.message),
  );

  Widget _program(AppLocalizations l10n, SearchHit<ProgramRecordings> hit) {
    final program = hit.item.program;
    return _withReason(
      l10n,
      hit.found,
      ProgramRow(
        recordings: hit.item,
        artwork: widget.viewModel.artworkOf(program.artwork),
        onTap: () {
          widget.viewModel.remember();
          widget.onOpen(program);
        },
      ),
    );
  }

  Widget _episode(AppLocalizations l10n, SearchHit<Episode> hit) {
    final episode = hit.item;
    final player = widget.player;
    return _withReason(
      l10n,
      hit.found,
      EpisodeRow(
        key: ValueKey(episode.id),
        episode: episode,
        artwork: widget.viewModel.artworkOf(episode.artwork),
        programme: episode.programme,
        status: player.statusOf(episode),
        onToggle: !player.canPlay
            ? null
            : () {
                widget.viewModel.remember();
                episode.kind == EpisodeKind.video
                    ? widget.onOpenVideo(episode)
                    : player.toggle(episode);
              },
      ),
    );
  }

  /// Says why a row is here when that isn't in its name.
  Widget _withReason(AppLocalizations l10n, SearchField? found, Widget row) {
    final reason = switch (found) {
      SearchField.person => l10n.searchFoundPerson,
      SearchField.topic => l10n.searchFoundTopic,
      SearchField.description => l10n.searchFoundDescription,
      SearchField.day => l10n.searchFoundDay,
      _ => null,
    };
    if (reason == null) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        row,
        Padding(
          padding: const EdgeInsets.fromLTRB(84, 0, 16, 8),
          child: Text(reason, style: AppTheme.episodeNote),
        ),
      ],
    );
  }
}

import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/episode_catalog.dart';
import 'package:radiomadhuban/domain/models/program.dart';
import 'package:radiomadhuban/domain/search/search_words.dart';

/// Where a word was found.
enum SearchField { title, person, program, topic, date, description, day }

/// One result. [found] is set when the reason isn't in what the row shows
/// anyway, so the screen can say why it is there.
typedef SearchHit<T> = ({T item, double score, SearchField? found});

/// What a search found, best first.
class SearchResults {
  const SearchResults._(
    this._asked, {
    required this.isClose,
    required this.programs,
    required this.programEpisodes,
    required this.podcasts,
    required this.podcastEpisodes,
    required this.savedEpisodes,
  });

  final List<String> _asked;

  /// True when nothing matched and these are close spellings.
  final bool isClose;

  final List<SearchHit<ProgramRecordings>> programs;
  final List<SearchHit<Episode>> programEpisodes;
  final List<SearchHit<ProgramRecordings>> podcasts;
  final List<SearchHit<Episode>> podcastEpisodes;

  /// Of those on the phone that the station no longer lists.
  final List<SearchHit<Episode>> savedEpisodes;

  bool get isEmpty =>
      programs.isEmpty &&
      programEpisodes.isEmpty &&
      podcasts.isEmpty &&
      podcastEpisodes.isEmpty &&
      savedEpisodes.isEmpty;

  /// Whether to mark [word], a word shown in a result.
  bool marks(String word) {
    final shown = plain(word);
    return shown.isNotEmpty &&
        _asked.any((asked) => matchOf(asked, shown, close: isClose) > 0);
  }
}

/// Searches everything in a catalogue, on the phone. Make one for each
/// catalogue: it reads all words once, so each search is quick.
class CatalogSearch {
  /// [saved] are recordings on the phone that [catalog] may no longer have.
  CatalogSearch(EpisodeCatalog catalog, {Iterable<Episode> saved = const []}) {
    for (final recordings in catalog.byProgram()) {
      if (!recordings.program.isOther) _programs.add(_program(recordings));
      _addEpisodes(_programEpisodes, recordings);
    }
    for (final recordings in catalog.byAlbum()) {
      _podcasts.add(_program(recordings));
      _addEpisodes(_podcastEpisodes, recordings);
    }
    final listed = {for (final episode in catalog.episodes) episode.id};
    for (final episode in saved) {
      if (!listed.contains(episode.id)) _saved.add(_episode(episode, null));
    }
  }

  static const _months = [
    'January', 'February', 'March', 'April', 'May', 'June', 'July', //
    'August', 'September', 'October', 'November', 'December',
  ];
  static const _days = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', //
    'Sunday',
  ];

  /// Every word there is, and its place in the lists of [_Entry].
  final Map<String, int> _places = {};

  final List<_Entry<ProgramRecordings>> _programs = [];
  final List<_Entry<Episode>> _programEpisodes = [];
  final List<_Entry<ProgramRecordings>> _podcasts = [];
  final List<_Entry<Episode>> _podcastEpisodes = [];
  final List<_Entry<Episode>> _saved = [];

  /// Whether [query] is enough to search for.
  static bool isEnough(String query) =>
      query.trim().length > 1 && wordsOf(query).isNotEmpty;

  /// Every word of [query] must be somewhere in a result. Close spellings
  /// are tried only if nothing at all matches.
  SearchResults find(String query) {
    final asked = searchWordsOf(query);
    final exact = _find(asked, close: false);
    return exact.isEmpty ? _find(asked, close: true) : exact;
  }

  SearchResults _find(List<String> asked, {required bool close}) {
    // Each different word is compared once, however often it is used.
    final words = _places.keys.toList();
    final matches = [
      for (final one in asked)
        [for (final word in words) matchOf(one, word, close: close)],
    ];
    List<SearchHit<T>> hits<T>(List<_Entry<T>> entries) {
      final found = [
        for (final (index, entry) in entries.indexed)
          if (_hit(entry, matches) case final hit?) (index: index, hit: hit),
      ];
      // The same score keeps the list's own order.
      found.sort((a, b) {
        final byScore = b.hit.score.compareTo(a.hit.score);
        return byScore != 0 ? byScore : a.index.compareTo(b.index);
      });
      return [for (final (index: _, :hit) in found) hit];
    }

    return SearchResults._(
      asked,
      isClose: close,
      programs: hits(_programs),
      programEpisodes: hits(_programEpisodes),
      podcasts: hits(_podcasts),
      podcastEpisodes: hits(_podcastEpisodes),
      savedEpisodes: hits(_saved),
    );
  }

  static SearchHit<T>? _hit<T>(_Entry<T> entry, List<List<double>> matches) {
    if (matches.isEmpty) return null;
    var score = 0.0;
    var reasonScore = 0.0;
    SearchField? reason;
    for (final match in matches) {
      var best = 0.0;
      SearchField? bestField;
      for (final (:field, :weight, :words) in entry.fields) {
        for (final word in words) {
          final value = match[word] * weight;
          if (value > best) {
            best = value;
            bestField = field;
          }
        }
      }
      if (bestField == null) return null;
      score += best;
      final isShown = switch (bestField) {
        SearchField.title || SearchField.program || SearchField.date => true,
        _ => false,
      };
      if (!isShown && best > reasonScore) {
        reasonScore = best;
        reason = bestField;
      }
    }
    return (item: entry.item, score: score, found: reason);
  }

  void _addEpisodes(List<_Entry<Episode>> list, ProgramRecordings recordings) {
    for (final episode in recordings.episodes) {
      list.add(_episode(episode, recordings.program));
    }
  }

  _Entry<ProgramRecordings> _program(ProgramRecordings recordings) {
    final program = recordings.program;
    return _Entry(recordings, [
      _field(SearchField.title, 12, [program.name, program.nameHindi]),
      _field(SearchField.person, 7, [program.rj]),
      _field(SearchField.topic, 5, [program.topic]),
      _field(SearchField.description, 3, [program.description]),
      _field(SearchField.day, 2, [
        for (final day in program.airDays) _days[day - 1],
      ]),
    ]);
  }

  _Entry<Episode> _episode(Episode episode, Program? program) {
    final date = episode.broadcastAt?.wallClock;
    return _Entry(episode, [
      _field(SearchField.title, 10, [episode.title]),
      _field(SearchField.person, 7, [
        episode.guest,
        // The program's own RJ is found with the program.
        if (episode.rj != program?.rj) episode.rj,
      ]),
      _field(SearchField.program, 5, [episode.programme, program?.nameHindi]),
      _field(SearchField.topic, 4.5, [program?.topic]),
      _field(SearchField.date, 4, [
        if (date != null) '${date.day} ${_months[date.month - 1]} ${date.year}',
      ]),
      _field(SearchField.description, 2, [episode.description]),
    ]);
  }

  _Field _field(SearchField field, double weight, List<String?> texts) => (
    field: field,
    weight: weight,
    words: [
      for (final text in texts)
        if (text != null)
          for (final word in wordsOf(text))
            _places.putIfAbsent(word, () => _places.length),
    ],
  );
}

typedef _Field = ({SearchField field, double weight, List<int> words});

class _Entry<T> {
  _Entry(this.item, this.fields);

  final T item;
  final List<_Field> fields;
}

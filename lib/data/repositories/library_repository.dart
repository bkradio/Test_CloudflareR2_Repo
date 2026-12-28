import 'package:flutter/foundation.dart';

import 'package:radiomadhuban/data/services/library/saved_words_store.dart';

/// What the listener follows, likes and has searched for. Kept on the phone
/// only: no account, and nothing is sent.
///
/// Not to be confused with the main app's "Follow us", its social media.
class LibraryRepository {
  LibraryRepository({
    SavedWordsStore? followed,
    SavedWordsStore? liked,
    SavedWordsStore? searches,
  }) : _followed = _SavedSet(followed ?? SavedWordsStore('programs.followed')),
       _liked = _SavedSet(liked ?? SavedWordsStore('episodes.liked')),
       _searches = _SavedSet(searches ?? SavedWordsStore('search.recent'));

  /// How many searches are remembered.
  static const maxSearches = 8;

  final _SavedSet _followed;
  final _SavedSet _liked;
  final _SavedSet _searches;

  /// Programs and podcasts by `Program.key`, the latest last. One the station
  /// has removed stays, in case it comes back.
  ValueListenable<Set<String>> get followed => _followed.words;

  /// Recordings by id, the latest last.
  ValueListenable<Set<String>> get liked => _liked.words;

  /// The latest last.
  ValueListenable<Set<String>> get searches => _searches.words;

  Future<void> load() =>
      Future.wait([_followed.load(), _liked.load(), _searches.load()]);

  Future<void> toggleFollow(String programKey) => _followed.toggle(programKey);
  Future<void> toggleLike(String episodeId) => _liked.toggle(episodeId);

  Future<void> addSearch(String text) => _searches.change((words) {
    final next = {...words}
      ..remove(text)
      ..add(text);
    return next.length > maxSearches
        ? next.skip(next.length - maxSearches).toSet()
        : next;
  });
  Future<void> clearSearches() => _searches.change((_) => {});
}

class _SavedSet {
  _SavedSet(this._store);

  final SavedWordsStore _store;
  final words = ValueNotifier<Set<String>>(const {});
  Future<void>? _loading;

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async => words.value = await _store.load();

  Future<void> toggle(String word) => change(
    (now) => now.contains(word) ? ({...now}..remove(word)) : {...now, word},
  );

  /// Loads first, so nothing saved is ever lost.
  Future<void> change(Set<String> Function(Set<String> now) next) async {
    await load();
    words.value = next(words.value);
    await _store.save(words.value);
  }
}

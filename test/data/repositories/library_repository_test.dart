import 'package:flutter_test/flutter_test.dart';
import 'package:radiomadhuban/data/repositories/library_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('what is followed and liked is remembered after a restart', () async {
    final before = LibraryRepository();
    await before.toggleFollow('jpmak');
    await before.toggleFollow('album:songs');
    await before.toggleFollow('jpmak');
    await before.toggleLike('a');
    expect(before.followed.value, {'album:songs'});

    final after = LibraryRepository();
    // Before it has loaded: what was saved must not be lost.
    await after.toggleFollow('suprabhat');
    await after.load();
    expect(after.followed.value, {'album:songs', 'suprabhat'});
    expect(after.liked.value, {'a'});
  });

  test('keeps the latest searches, each once', () async {
    final library = LibraryRepository();
    for (var i = 0; i < 10; i++) {
      await library.addSearch('$i');
    }
    await library.addSearch('5');
    expect(library.searches.value.toList(), [
      '2', '3', '4', '6', '7', '8', '9', '5', //
    ]);
    await library.clearSearches();
    expect(library.searches.value, isEmpty);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:radiomadhuban/data/repositories/episode_repository.dart';
import 'package:radiomadhuban/data/services/episodes/catalog_source.dart';
import 'package:radiomadhuban/domain/models/episode_catalog.dart';

import '../../../testing/fakes/fake_catalog_source.dart';
import '../../../testing/fakes/fake_saved_catalog_store.dart';

void main() {
  const old = EpisodeCatalog([], skipped: 1);
  const fresh = EpisodeCatalog([], skipped: 2);

  test('shows the saved list first, then the download, and saves it', () async {
    final store = FakeSavedCatalogStore(old);
    final repository = EpisodeRepository(
      FakeCatalogSource(fresh),
      saved: store,
    );
    final shown = <CatalogState>[];
    repository.state.addListener(() => shown.add(repository.state.value));
    await repository.load();
    expect(shown, [
      (catalog: old, refresh: CatalogRefresh.running),
      (catalog: fresh, refresh: CatalogRefresh.done),
    ]);
    expect(store.saved, fresh);
  });

  test('offline or rejected keeps the list and the saved copy', () async {
    final store = FakeSavedCatalogStore(old);
    final source = FakeCatalogSource();
    final repository = EpisodeRepository(source, saved: store);
    await repository.load();
    expect(repository.state.value, (
      catalog: old,
      refresh: CatalogRefresh.offline,
    ));
    source.result = const CatalogRejected();
    await repository.load();
    expect(repository.state.value, (
      catalog: old,
      refresh: CatalogRefresh.failed,
    ));
    expect(store.saved, old);
  });

  test('loads at the same time share one download', () async {
    final source = FakeCatalogSource(fresh);
    final repository = EpisodeRepository(source);
    await Future.wait([repository.load(), repository.load()]);
    expect(source.downloadCalls, 1);
    await repository.load();
    expect(source.downloadCalls, 2);
  });
}

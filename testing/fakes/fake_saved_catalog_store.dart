import 'package:radiomadhuban/data/services/episodes/saved_catalog_store.dart';
import 'package:radiomadhuban/domain/models/episode_catalog.dart';

/// A [SavedCatalogStore] in memory.
class FakeSavedCatalogStore implements SavedCatalogStore {
  FakeSavedCatalogStore([this.saved]);

  EpisodeCatalog? saved;

  @override
  Future<EpisodeCatalog?> load() async => saved;

  @override
  Future<void> save(EpisodeCatalog catalog) async => saved = catalog;
}

import 'package:radiomadhuban/data/services/episodes/catalog_source.dart';
import 'package:radiomadhuban/domain/models/episode_catalog.dart';

/// A [CatalogSource] with no network. Offline unless given a catalogue; set
/// [result] to change what the next download gives.
class FakeCatalogSource implements CatalogSource {
  FakeCatalogSource([EpisodeCatalog? catalog])
    : result = catalog == null
          ? const CatalogUnreachable()
          : CatalogDownloaded(catalog);

  CatalogDownload result;
  int downloadCalls = 0;

  @override
  Future<CatalogDownload> download() async {
    downloadCalls++;
    return result;
  }
}

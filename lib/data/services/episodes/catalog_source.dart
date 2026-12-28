import 'package:radiomadhuban/domain/models/episode_catalog.dart';

/// How a download of the catalogue ended. Only [CatalogUnreachable] means
/// "offline"; [CatalogRejected] is a mistake in the bucket.
sealed class CatalogDownload {
  const CatalogDownload();
}

/// The catalogue was downloaded and can be read.
final class CatalogDownloaded extends CatalogDownload {
  const CatalogDownloaded(this.catalog);
  final EpisodeCatalog catalog;
}

/// The bucket could not be reached: no network or a timeout.
final class CatalogUnreachable extends CatalogDownload {
  const CatalogUnreachable();
}

/// The server answered, but with no usable catalogue: the file is missing,
/// broken, or the bucket refused the request.
final class CatalogRejected extends CatalogDownload {
  const CatalogRejected();
}

/// Where the catalogue comes from, as `EpisodeRepository` sees it:
/// `R2CatalogSource` or `SampleCatalogSource` in the app, a fake in tests.
abstract interface class CatalogSource {
  /// Never throws.
  Future<CatalogDownload> download();
}

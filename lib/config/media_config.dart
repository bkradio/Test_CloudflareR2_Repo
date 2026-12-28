/// Where the programmes live on Cloudflare R2.
///
/// The address is public, not a secret. **Never put an R2 access key in the
/// app**: keys can be read out of any published app.
abstract final class MediaConfig {
  static const _baseUrl = String.fromEnvironment(
    'R2_BASE_URL',
    defaultValue: 'https://pub-c35e9cd204bc410d91ff988244758f89.r2.dev',
  );

  /// The bucket's public address: the demo bucket, unless
  /// `--dart-define=R2_BASE_URL=…` names another. Null when that is empty
  /// (`R2_BASE_URL=`); the app then shows the built-in sample list.
  static final Uri? baseUrl = parseBaseUrl(_baseUrl);

  /// The list of programmes, at the top of the bucket.
  static const catalogFile = 'catalog.json';

  /// The sample list shipped with the app.
  static const sampleCatalogAsset = 'assets/catalog/sample_catalog.json';

  /// How long a catalogue download may take before the app treats it as
  /// offline. Long enough for a list of thousands of files on a slow
  /// connection; a saved list shows meanwhile.
  static const catalogTimeout = Duration(seconds: 30);

  /// How long a picture may take to be saved with its recording.
  static const pictureTimeout = Duration(seconds: 30);

  /// [text] as an `https` address ending in `/`, so relative paths resolve
  /// inside it. Null when empty; throws on anything that isn't `https`, so a
  /// typing mistake shows at once and not as an empty list.
  static Uri? parseBaseUrl(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;
    final uri = Uri.parse(trimmed.endsWith('/') ? trimmed : '$trimmed/');
    if (uri.scheme != 'https' || uri.host.isEmpty) {
      throw FormatException('R2_BASE_URL must be an https address', text);
    }
    return uri;
  }

  /// The address of [path], a file in the bucket at [base]. Each part is
  /// encoded, so names with spaces, Hindi letters, `#`, `?` or `+` work.
  static Uri fileUrl(Uri base, String path) => base.replace(
    path: [
      '',
      ...base.pathSegments.where((part) => part.isNotEmpty),
      ...path.split('/'),
    ].map(Uri.encodeComponent).join('/'),
  );
}

/// Every route path in the app, in one place (R12).
abstract final class Routes {
  /// The programs. The main app has Home here; there it moves to its own
  /// path.
  static const programs = '/';

  /// Below [programs], so Back returns there. Keys and ids can hold any
  /// character.
  static const program = 'program/:programKey';
  static const video = 'video/:episodeId';

  /// Beside the programs, as a download may no longer be in any.
  static const downloads = 'downloads';
  static const downloadedVideo = 'video/:episodeId';

  /// The followed programs' code never says just "follow": the main app has
  /// "Follow us" (social media) at `/follow`.
  static const library = 'library';
  static const libraryVideo = 'video/:episodeId';
  static const libraryPath = '/$library';
  static String libraryVideoPath(String episodeId) =>
      '$libraryPath/video/${Uri.encodeComponent(episodeId)}';

  /// The main app has a Search tab at this path.
  static const search = 'search';
  static const searchVideo = 'video/:episodeId';
  static const searchPath = '/$search';
  static String searchVideoPath(String episodeId) =>
      '$searchPath/video/${Uri.encodeComponent(episodeId)}';

  static const downloadsPath = '/$downloads';

  static String downloadedVideoPath(String episodeId) =>
      '$downloadsPath/video/${Uri.encodeComponent(episodeId)}';

  static String programPath(String programKey) =>
      '/program/${Uri.encodeComponent(programKey)}';

  static String videoPath(String programKey, String episodeId) =>
      '${programPath(programKey)}/video/${Uri.encodeComponent(episodeId)}';
}

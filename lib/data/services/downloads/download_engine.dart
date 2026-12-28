/// What a transfer is doing, without the plugin's own types.
enum TransferPhase { waiting, waitingForWifi, running, done, failed }

/// [progress] is 0 to 1, or null while unknown.
typedef TransferUpdate = ({String id, TransferPhase phase, double? progress});

/// Moves files from the network to the phone, also while the app is closed.
/// `BackgroundDownloadEngine` is the real one; tests use a fake.
///
/// A file appears under its name only once it is complete.
abstract interface class DownloadEngine {
  /// Nothing more is sent about a transfer after [cancel].
  Stream<TransferUpdate> get updates;

  /// Reconnects to transfers left from the last time the app was open, and
  /// gives their ids.
  Future<Set<String>> start();

  /// Saves [url] as [fileName] in [folder], inside the app support folder.
  Future<void> download({
    required String id,
    required Uri url,
    required String folder,
    required String fileName,
    required bool wifiOnly,
  });

  Future<void> useMobileData(String id);
  Future<void> cancel(String id);
}

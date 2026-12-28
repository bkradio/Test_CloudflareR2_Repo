import 'dart:async';

import 'package:background_downloader/background_downloader.dart';

import 'package:radiomadhuban/data/services/downloads/download_engine.dart';

/// [DownloadEngine] on the `background_downloader` plugin.
class BackgroundDownloadEngine implements DownloadEngine {
  final _downloader = FileDownloader();
  final _updates = StreamController<TransferUpdate>.broadcast();

  /// Transfers being followed, by episode id.
  final Map<String, Transfer> _transfers = {};

  @override
  Stream<TransferUpdate> get updates => _updates.stream;

  @override
  Future<Set<String>> start() async {
    // Recordings can be downloaded again, so they don't belong in a backup.
    // Android's backup is off in AndroidManifest.xml.
    await _downloader.configure(
      iOSConfig: (Config.excludeFromCloudBackup, Config.always),
    );
    await _downloader.start(autoCleanDatabase: true);
    for (final transfer in _downloader.transfers.active()) {
      _follow(transfer.task.metaData, transfer);
    }
    return {..._transfers.keys};
  }

  @override
  Future<void> download({
    required String id,
    required Uri url,
    required String folder,
    required String fileName,
    required bool wifiOnly,
  }) async {
    final transfer = await _downloader.transfers.start(
      DownloadTask(
        url: url.toString(),
        filename: fileName,
        directory: folder,
        baseDirectory: BaseDirectory.applicationSupport,
        updates: Updates.statusAndProgress,
        requiresWiFi: wifiOnly,
        retries: 3,
        // Carries on where it stopped, also past Android's 9-minute limit.
        allowPause: true,
        metaData: id,
      ),
    );
    _follow(id, transfer);
  }

  @override
  Future<void> useMobileData(String id) async {
    final transfer = _transfers[id];
    if (transfer == null) return;
    await transfer.allowCellular();
    _send(id, transfer);
  }

  @override
  Future<void> cancel(String id) async {
    final transfer = _transfers.remove(id);
    if (transfer == null) return;
    await transfer.cancel();
    _downloader.transfers.remove(transfer.taskId);
  }

  void _follow(String id, Transfer transfer) {
    _transfers[id] = transfer;
    void send() => _send(id, transfer);
    transfer.statusNotifier.addListener(send);
    transfer.progressNotifier.addListener(send);
    transfer.holdReasonNotifier.addListener(send);
    send();
  }

  void _send(String id, Transfer transfer) {
    if (_transfers[id] != transfer) return;
    final phase = _phaseOf(transfer);
    if (phase == TransferPhase.done || phase == TransferPhase.failed) {
      _transfers.remove(id);
    }
    _updates.add((
      id: id,
      phase: phase,
      progress: transfer.progressNotifier.value,
    ));
  }

  TransferPhase _phaseOf(Transfer transfer) {
    // iOS calls a transfer running while it still waits for Wi-Fi.
    final needsWifi = transfer.task.requiresWiFi && !_downloader.isWiFi;
    return switch (transfer.status) {
      TaskStatus.complete => TransferPhase.done,
      // Cancelled here means by the system; the listener's own cancel is
      // no longer followed.
      TaskStatus.failed ||
      TaskStatus.notFound ||
      TaskStatus.canceled => TransferPhase.failed,
      TaskStatus.running
          when !needsWifi || (transfer.progressNotifier.value ?? 0) > 0 =>
        TransferPhase.running,
      _ when needsWifi && _downloader.isConnected =>
        TransferPhase.waitingForWifi,
      _ => TransferPhase.waiting,
    };
  }
}

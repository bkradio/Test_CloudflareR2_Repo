import 'dart:async';

import 'package:radiomadhuban/data/services/downloads/download_engine.dart';

typedef StartedDownload = ({
  String id,
  Uri url,
  String folder,
  String fileName,
  bool wifiOnly,
});

/// Records what it is asked to do. Tests send the updates.
class FakeDownloadEngine implements DownloadEngine {
  final _updates = StreamController<TransferUpdate>.broadcast(sync: true);

  /// Sent by [start], as for downloads left from last time.
  final List<TransferUpdate> unfinished = [];
  final List<StartedDownload> started = [];
  final List<String> mobileData = [];
  final List<String> cancelled = [];

  void send(String id, TransferPhase phase, [double? progress]) =>
      _updates.add((id: id, phase: phase, progress: progress));

  @override
  Stream<TransferUpdate> get updates => _updates.stream;

  @override
  Future<Set<String>> start() async {
    unfinished.forEach(_updates.add);
    return {for (final update in unfinished) update.id};
  }

  @override
  Future<void> download({
    required String id,
    required Uri url,
    required String folder,
    required String fileName,
    required bool wifiOnly,
  }) async => started.add((
    id: id,
    url: url,
    folder: folder,
    fileName: fileName,
    wifiOnly: wifiOnly,
  ));

  @override
  Future<void> useMobileData(String id) async => mobileData.add(id);

  @override
  Future<void> cancel(String id) async => cancelled.add(id);
}

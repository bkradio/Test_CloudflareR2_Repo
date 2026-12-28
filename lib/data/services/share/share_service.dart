import 'dart:ui' show Rect;

import 'package:share_plus/share_plus.dart';

import 'package:radiomadhuban/data/services/logging/app_log.dart';

/// Opens the system share sheet (PLY-23). Wraps `share_plus`.
class ShareService {
  static const _log = AppLog('share');

  /// Shares [text]. [origin] is the on-screen rect of the tapped button:
  /// the iPad anchors its share popover there. False if the sheet could not
  /// open; never throws.
  Future<bool> shareText(String text, {Rect? origin}) async {
    String result;
    try {
      final shared = await SharePlus.instance.share(
        ShareParams(text: text, sharePositionOrigin: origin),
      );
      result = shared.status.name;
    } catch (e) {
      result = 'failed';
    }
    // The result only: no text or links in the log (C-2, observability.md).
    _log.event('open', {'result': result});
    return result != 'failed';
  }
}

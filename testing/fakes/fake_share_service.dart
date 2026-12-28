import 'dart:ui' show Rect;

import 'package:radiomadhuban/data/services/share/share_service.dart';

/// A [ShareService] that records what would be shared, for tests. Opens no
/// share sheet.
class FakeShareService implements ShareService {
  /// Every call, in order.
  final shared = <({String text, Rect? origin})>[];

  /// What each call returns.
  bool result = true;

  @override
  Future<bool> shareText(String text, {Rect? origin}) async {
    shared.add((text: text, origin: origin));
    return result;
  }
}

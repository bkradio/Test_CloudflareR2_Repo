import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:radiomadhuban/data/services/audio/episode_audio_handler.dart';
import 'package:radiomadhuban/domain/models/episode_playback.dart';

void main() {
  test('release builds keep the icon of every lock-screen control', () {
    final kept = File('android/app/src/main/res/raw/keep.xml')
        .readAsStringSync();
    for (final status in EpisodeStatus.values) {
      final state = playbackStateFor(status, Duration.zero);
      for (final control in state.controls) {
        expect(kept, contains('@${control.androidIcon}'));
      }
    }
  });
}

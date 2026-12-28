import 'package:flutter_test/flutter_test.dart';
import 'package:radiomadhuban/ui/core/formatting/episode_text.dart';

void main() {
  test('durations', () {
    expect(durationText(const Duration(seconds: 5)), '0:05');
    expect(durationText(const Duration(minutes: 30)), '30:00');
    expect(durationText(const Duration(hours: 1, minutes: 1)), '1:01:00');
  });

  test('sizes', () {
    expect(megabytesText(28800000), '28.8');
    expect(megabytesText(12), '0.1');
  });
}

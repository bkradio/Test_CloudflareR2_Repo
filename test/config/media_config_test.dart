import 'package:flutter_test/flutter_test.dart';
import 'package:radiomadhuban/config/media_config.dart';

void main() {
  test('file addresses encode spaces, Hindi and special characters', () {
    final base = MediaConfig.parseBaseUrl('https://bucket.test/radio')!;
    final url = MediaConfig.fileUrl(base, 'audio/a b/#1? नमूना 50%.mp3');
    expect(url.pathSegments, ['radio', 'audio', 'a b', '#1? नमूना 50%.mp3']);
    expect(url.hasQuery || url.hasFragment, isFalse);
    expect(
      url.toString(),
      startsWith('https://bucket.test/radio/audio/a%20b/'),
    );
  });

  test('any file name in the bucket gets its exact address', () {
    const path = 'Old Albums/A & B/50% #1? a+b ओम.mp3';
    final url = MediaConfig.fileUrl(Uri.parse('https://bucket.test/'), path);
    expect(url.query, isEmpty);
    expect(url.fragment, isEmpty);
    expect(url.pathSegments.join('/'), path);
    expect(url.toString(), contains('a%2Bb%20%E0%A4%93'));
  });

  test('a plain run uses the demo bucket', () {
    expect(MediaConfig.baseUrl?.scheme, 'https');
  });
}

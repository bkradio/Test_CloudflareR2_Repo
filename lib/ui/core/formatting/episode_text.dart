/// A recording's length: `30:00`, or `1:01:00` from one hour.
String durationText(Duration duration) {
  String two(int n) => n.toString().padLeft(2, '0');
  final minutes = duration.inMinutes % 60;
  final seconds = two(duration.inSeconds % 60);
  return duration.inHours > 0
      ? '${duration.inHours}:${two(minutes)}:$seconds'
      : '$minutes:$seconds';
}

/// A file's size in megabytes of 1,000,000 bytes, as phones show it: `28.8`.
/// Never `0.0`, for a very small file.
String megabytesText(int bytes) {
  final megabytes = bytes / 1000000;
  return (megabytes < 0.1 ? 0.1 : megabytes).toStringAsFixed(1);
}

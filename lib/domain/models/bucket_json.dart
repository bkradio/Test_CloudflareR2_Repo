/// Reading `catalog.json` fields that people may have typed.
library;

/// The text of [key]. Throws [FormatException] if it is missing or empty.
String requiredText(Map<Object?, Object?> json, String key) =>
    optionalText(json[key]) ?? (throw FormatException('entry has no $key'));

/// Trimmed; null when empty or not text.
String? optionalText(Object? value) {
  if (value is! String) return null;
  final text = value.trim();
  return text.isEmpty ? null : text;
}

String? optionalBucketPath(Object? value) {
  final path = optionalText(value);
  return path == null ? null : bucketPath(path);
}

/// [path], if it stays inside the bucket. Throws [FormatException] if not.
String bucketPath(String path) {
  if (path.startsWith('/') ||
      path.contains('://') ||
      path.split('/').contains('..')) {
    throw FormatException('not a path inside the bucket', path);
  }
  return path;
}

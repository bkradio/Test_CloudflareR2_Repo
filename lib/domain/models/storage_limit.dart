/// How much space downloads may take, as the listener can choose it. Counted
/// as phones do: 1 GB is 1,000,000,000 bytes.
enum StorageLimit {
  mb500(500000000),
  gb1(1000000000),
  gb2(2000000000);

  const StorageLimit(this.bytes);

  final int bytes;

  /// Until the listener chooses.
  static const standard = gb1;
}

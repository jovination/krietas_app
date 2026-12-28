/// The private, device-local catalog of records that own imported files.
abstract interface class AttachmentStore {
  Map<String, dynamic> read();
  void write(Map<String, dynamic> records);

  /// Run once, after successfully decoding all owners and before opening the UI.
  void cleanAtStartup();
}

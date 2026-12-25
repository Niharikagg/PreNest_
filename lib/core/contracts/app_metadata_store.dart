abstract class AppMetadataStore {
  Future<String?> readAppMetadata(String key);

  Future<Map<String, String>> readAppMetadataByPrefix(String prefix);

  Future<void> writeAppMetadata(String key, String value);
}

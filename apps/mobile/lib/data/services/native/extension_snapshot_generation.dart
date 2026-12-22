import '../local/local_database.dart';

/// Fortlaufende Generation der App-Group-Stände dieser Installation. Die
/// native Seite weist jede Generation ab, die nicht über der letzten
/// Sperrgeneration liegt; so bleibt ein später Aufruf eines abgemeldeten
/// Kontos wirkungslos.
class ExtensionSnapshotGeneration {
  const ExtensionSnapshotGeneration(this._installationDatabase);

  static const _key = 'native-feature-generation';

  final LocalDatabase _installationDatabase;

  Future<int> next() => _installationDatabase.transaction(() async {
    final table = _installationDatabase.installationMetadata;
    final row = await (_installationDatabase.select(
      table,
    )..where((entry) => entry.key.equals(_key))).getSingleOrNull();
    final next = (int.tryParse(row?.value ?? '') ?? 0) + 1;
    await _installationDatabase
        .into(table)
        .insertOnConflictUpdate(
          InstallationMetadataCompanion.insert(key: _key, value: '$next'),
        );
    return next;
  });
}

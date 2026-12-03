import 'package:flutter/services.dart';

import '../../../domain/models/release_notes/release_notes.dart';
import '../../services/local/local_database.dart';

/// Pfad des gebündelten Assets; siehe `pubspec.yaml`.
const releaseNotesAsset = 'assets/release_notes/release_notes.json';

/// Lädt die Release Notes dieses Builds. Fehlt das Asset oder ist es
/// unlesbar, gibt es keine Notes.
Future<ReleaseNotes?> loadBundledReleaseNotes([AssetBundle? bundle]) async {
  try {
    final source = await (bundle ?? rootBundle).loadString(
      releaseNotesAsset,
      cache: false,
    );
    return ReleaseNotes.tryParse(source);
  } on Object {
    return null;
  }
}

/// Zuletzt gesehene Release-Notes-Version.
abstract interface class ReleaseNotesSeenStore {
  Future<String?> read();
  Future<void> markSeen(String version);
}

/// Speicher in den Installations-Metadaten: einmal je Installation, nicht je
/// Konto, damit ein Kontowechsel das Sheet nicht erneut zeigt.
class InstallationReleaseNotesSeenStore implements ReleaseNotesSeenStore {
  InstallationReleaseNotesSeenStore(this.database);

  static const key = 'releaseNotes.lastSeenVersion';

  final LocalDatabase database;

  @override
  Future<String?> read() async {
    final row = await (database.select(
      database.installationMetadata,
    )..where((table) => table.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  @override
  Future<void> markSeen(String version) => database
      .into(database.installationMetadata)
      .insertOnConflictUpdate(
        InstallationMetadataCompanion.insert(key: key, value: version),
      );
}

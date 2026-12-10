import 'dart:io';

import 'package:gainer_mobile/domain/models/training/body_map_export.dart';

/// Schreibt die Körperkarte für die Teilen-Seite des Servers nach
/// `src/Gainer.Api/Sharing/body-map.json`. Aufruf aus `apps/mobile`:
/// `dart run tool/export_body_map.dart`.
void main() {
  File(bodyMapExportPath).writeAsStringSync(bodyMapExportJson());
  stdout.writeln('Geschrieben: $bodyMapExportPath');
}

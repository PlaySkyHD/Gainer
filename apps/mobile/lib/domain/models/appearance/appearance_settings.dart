/// Erscheinungsbild der App (Mehr › Darstellung): [system] folgt iOS,
/// [light] und [dark] erzwingen den Modus, auch für native Dialoge.
enum AppearanceMode { system, light, dark }

/// Darstellungswahl, nur auf dem Gerät gespeichert (Spec 8.1): kein Konto,
/// kein Sync, Abmelden und Kontowechsel behalten sie.
final class AppearanceSettings {
  const AppearanceSettings({
    this.mode = AppearanceMode.system,
    this.colorWorldId = defaultColorWorldId,
  });

  /// Id der Standard-Farbwelt „Graphit“. Ids werden nie umbenannt.
  static const defaultColorWorldId = 'signal';

  /// Ersetzte Farbwelten (R5): Eine alte Id lädt als ihre Nachfolgerin, das
  /// nächste Speichern schreibt die neue Id. Dieselbe Tabelle steht in
  /// `GainerColorWorlds.legacyIds`, weil die Domain die Oberfläche nicht
  /// importiert; ein Test hält beide gleich.
  static const legacyColorWorldIds = {'mint': 'mitternacht'};

  final AppearanceMode mode;

  /// Gespeicherte Id der Farbwelt. Eine unbekannte Id löst die Oberfläche
  /// über die Registry der Farbwelten zur Standardwelt auf.
  final String colorWorldId;

  AppearanceSettings copyWith({AppearanceMode? mode, String? colorWorldId}) =>
      AppearanceSettings(
        mode: mode ?? this.mode,
        colorWorldId: colorWorldId ?? this.colorWorldId,
      );

  Map<String, Object?> toJson() => {
    'mode': mode.name,
    'colorWorldId': colorWorldId,
  };

  /// Liest tolerant: fehlende, unbekannte oder falsch getypte Werte ergeben
  /// die Standards, damit eine defekte Datei nie den Start verhindert.
  factory AppearanceSettings.fromJson(Object? json) {
    if (json is! Map) return const AppearanceSettings();
    final mode = json['mode'];
    final world = json['colorWorldId'];
    return AppearanceSettings(
      mode: AppearanceMode.values.firstWhere(
        (candidate) => candidate.name == mode,
        orElse: () => AppearanceMode.system,
      ),
      colorWorldId: world is String && world.isNotEmpty
          ? legacyColorWorldIds[world] ?? world
          : defaultColorWorldId,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppearanceSettings &&
      other.mode == mode &&
      other.colorWorldId == colorWorldId;

  @override
  int get hashCode => Object.hash(mode, colorWorldId);

  @override
  String toString() =>
      'AppearanceSettings(mode: ${mode.name}, colorWorldId: $colorWorldId)';
}

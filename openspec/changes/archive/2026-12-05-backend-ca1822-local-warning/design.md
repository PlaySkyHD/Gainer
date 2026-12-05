# Design

## Context

`Directory.Build.props` setzt `TreatWarningsAsErrors=true`. `.editorconfig` hebt im Abschnitt `[*.cs]` die von Sonar importierten Analyzer-Regeln auf `warning`; der Abschnitt `[src/Gainer.Infrastructure/Persistence/Migrations/*.cs]` schaltet CA1861 für generierte Migrationen aus, die `sonar-backend.yml` nicht analysiert. Das Refinement von #657 hat auf main mit CA1822 auf `warning` einen grünen Gesamtbuild (0 Warnungen) und mit einer Probe-Instanzmethode einen roten Build gemessen.

## Goals / Non-Goals

**Goals:**
- CA1822 bricht den lokalen Build für alle C#-Projekte, auch Testprojekte.
- Generierte Migrationen bleiben frei von CA1822 und CA1861.

**Non-Goals:**
- Keine Änderung am Sonar-Gate, an SDK-/NuGet-Pinning, an weiteren Pfad-Ausnahmen oder an Produktcode ohne konkreten Verstoß.

## Decisions

- Konfiguration in `.editorconfig` statt `<WarningsAsErrors>` oder `AnalysisMode` in `Directory.Build.props`: gleiche Quelle wie die übrigen Sonar-Regeln, eine Regelquelle.
- Migrationen per Pfadabschnitt ausnehmen, analog CA1861: EF erzeugt dort Code, den Sonar nicht prüft.
- Sollten bis zur Umsetzung neue Verstöße auf main entstehen: nur gemeldete private/interne zustandsfreie Member `static` machen; Interface-, Override-, Framework- und MSTest-Verträge bleiben erhalten.

## Risks / Trade-offs

- Neue Bestandsverstöße zwischen Messung und Merge brechen den Build → Gesamtbuild vor dem Push wiederholen.
- Instanzmethoden ohne Instanzzugriff erzwingen künftig `static` oder eine lokal begründete Unterdrückung, wenn ein Vertrag die Instanzmethode verlangt; keine pauschale Unterdrückung je Projekt.

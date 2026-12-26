# Design

## Context

Der AppHost liest `openfoodfacts-contact-email` als Aspire-Parameter und reicht ihn als `OpenFoodFacts__ContactEmail` an die API weiter. Lokal soll der Wert aus den .NET-User-Secrets kommen, in der CI kommt er aus einer Umgebungsvariable.

## Goals / Non-Goals

**Goals:** Die beiden README-Befehle funktionieren in einem frischen Checkout, auch bei wiederholtem Start.

**Non-Goals:** Änderungen am Publish-Ergebnis, an der Produktion oder am Datenbankschema.

## Decisions

- **Feste Kennung `gainer-apphost`.** Alle Worktrees eines Rechners teilen sich Adresse und Datenbankpasswort. Das passt zum Volume `gainer-postgres-data`, das ebenfalls alle teilen.
- **Launch-Profil mit `Development`.** Das ist der Standardweg von .NET, den auch die API nutzt. `AddUserSecrets` in `Program.cs` wurde verworfen: Es lädt lokale Secrets auch beim Publish und lässt den Entwicklungsstart als `Production` laufen.
- **README-Befehle unverändert.** Eine Umgebungsvariable je Start wurde verworfen, weil ihr Name Bindestriche enthält, die `export` in der Shell nicht zulässt.

## Risks / Trade-offs

- Ein vor der Änderung angelegtes Volume enthält ein anderes Passwort. Die README nennt das Entfernen des Volumes und den Verlust der lokalen Daten.
- Die lokale API läuft im AppHost künftig als `Development`, wie beim direkten Start mit ihrem eigenen Profil.
- Ein lokal gespeichertes Secret geht einer gleichnamigen Umgebungsvariable vor (mit Aspire 17.0.2 geprüft). CI und Publish sind nicht betroffen, weil dort kein lokales Secret liegt.

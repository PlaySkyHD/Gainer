# Design

## D1 Zwei Rollen: Betreiber und Admin

`Gainer.Core.Access.AccountRoles` hält beide Rollennamen, damit `Infrastructure` sie ohne Verweis auf `Api` kennt:

- `AccountOwner`: Betreiber. Nur `--provision-account-operator` vergibt sie. Kein Endpunkt liest, vergibt oder entzieht sie. Der Server-Befehl `--apply-exercise-muscles` prüft künftig diese Rolle.
- `AccountOperator`: Admin für die Kontoverwaltung. Bleibt der Name der Policy und der Rolle, damit bestehende Tokens, Tests und der Session-Vertrag (`isAccountOperator`) gleich bleiben.

`AccountOperatorAuthorization.RoleName` verweist auf `AccountRoles.Operator`. Der Betreiber hat nach der Einrichtung beide Rollen. Ein Admin kann dem Betreiber die Admin-Rolle entziehen; die Betreiberrolle bleibt davon unberührt, der Server-Befehl funktioniert weiter.

Alternativ hätte man die bestehende Rolle umbenennen und eine neue Admin-Rolle einführen können. Das hätte die Policy, den Session-Vertrag und alle Tests geändert, ohne fachlichen Gewinn.

## D2 Datenmigration statt Reparatur im Provisioner

Die Migration `AddAccountOwnerRole` ändert kein Schema, sie schreibt Daten:

1. Rolle `AccountOwner` mit fester ID anlegen, falls kein Eintrag mit `NormalizedName = 'ACCOUNTOWNER'` existiert.
2. Jedem Konto mit `AccountOperator` die Rolle `AccountOwner` geben (`ON CONFLICT DO NOTHING`).

In Produktion existiert genau ein `AccountOperator`, das Betreiberkonto. Zum Zeitpunkt der Migration kann es noch keinen weiteren Admin geben, weil die Beförderung erst mit diesem Release kommt. `Down` entfernt Zuordnungen und Rolle wieder.

Der Provisioner endet weiterhin früh, sobald ein Betreiber existiert, und prüft dafür `AccountOwner`. Er legt beide Rollen an und vergibt beide. Ein Reparaturpfad im Provisioner wäre nur bei leerer Identity-Datenbank erreichbar und hilft dem Bestand daher nicht.

## D3 Admin-Policy prüft die Datenbank

Bisher prüfte die Policy `RequireRole(AccountOperator)` gegen den Claim im Access-Token. Der Claim lebt bis zu 15 Minuten. Neu: `AccountOperatorRequirement` mit `AccountOperatorAuthorizationHandler`. Der Handler liest die Nutzer-ID aus `ClaimTypes.NameIdentifier` und fragt `IAccountDirectoryService.IsActiveAccountOperatorAsync`. Die Abfrage ist eine `AsNoTracking`-Projektion über `user_roles`, `roles` und `users` (aktiv und bestätigt). `RequireAppToken()` bleibt davor, Connector-Tokens kommen nie durch.

Die Middleware prüft weiterhin pro Request die Geräte-Session; die Rollenprüfung ist eine zusätzliche Abfrage nur auf Admin-Endpunkten. Die Rollen-Claims im Token bleiben, werden aber für keine Entscheidung mehr gelesen.

## D4 Befördern und Entziehen

`PUT /api/v1/account-operator/accounts/{accountId}/role` mit `SetAccountRoleRequest(bool IsAccountOperator)`:

| Fall | Antwort |
| --- | --- |
| Rolle gesetzt oder schon im Zielzustand | 204 |
| Konto unbekannt | 404 |
| Konto nicht aktiv (ausstehend oder deaktiviert) | 409 `account_not_active` |
| Entziehen ließe keinen aktiven Admin übrig | 409 `last_account_operator` |

Nur aktive Konten (aktiv und mit angenommener Einladung) lassen sich ändern. Einladungen bleiben rollenlos; befördert wird erst nach der Annahme. Ein deaktivierter Admin behält seine Rolle, zählt aber nicht als aktiver Admin.

## D5 Letzter-Admin-Regel mit Sperre

`AccountStatusService` führt Rollenwechsel und Deaktivierung in einer Transaktion aus. Erste Anweisung ist `SELECT "Id" FROM identity.roles WHERE "NormalizedName" = 'ACCOUNTOPERATOR' FOR UPDATE`. Alle Änderungen, die die Zahl aktiver Admins senken können, nehmen diese Sperre; sie laufen dadurch nacheinander. Unter READ COMMITTED sieht die zweite Transaktion nach dem Warten den Commit der ersten.

Danach liest der Dienst das Zielkonto frisch (`Reload` gegen einen eventuell schon verfolgten Stand), zählt aktive Admins ohne das Zielkonto und schreibt nur, wenn mindestens einer bleibt. Die Deaktivierung widerruft die Geräte-Sessions in derselben Transaktion (`ExecuteUpdate` läuft in der aktiven Transaktion).

Gezählt werden nur aktive Admins mit angenommener Einladung. Sich selbst deaktivieren prüft weiterhin der Controller vorher (`operator_self_deactivation`). Eigene Rechte abgeben ist erlaubt, solange ein anderer aktiver Admin bleibt.

Ohne Sperre könnten zwei Admins A und B, die sich gleichzeitig gegenseitig herabstufen, beide „ein anderer bleibt“ zählen und beide schreiben. Der Integrationstest erzwingt genau diese Verschränkung: Ein Test-Interceptor hält jedes Speichern so lange an, bis beide Requests dort angekommen sind (höchstens kurz). Mit Sperre erreicht nur einer das Speichern; ohne Sperre kommen beide durch und der Test schlägt fehl.

Die Prüfung, ob der handelnde Admin innerhalb der Sperre noch Admin ist, entfällt bewusst: Die Invariante „mindestens ein aktiver Admin“ hält auch ohne sie, und die Policy hat die Rolle zu Beginn des Requests aus der Datenbank geprüft.

## D6 Kontoliste

`AccountSummaryResponse` bekommt `bool? IsAccountOperator = null` und `string? Status = null`. Beide sind optional, damit der OpenAPI-Vergleich sie nicht als neue Pflichtfelder meldet. Der Server füllt sie immer. `Status`:

- `pending`: Einladung noch nicht angenommen (`EmailConfirmed = false`).
- `deactivated`: angenommen, aber `IsActive = false`.
- `active`: sonst.

Die Liste enthält weiterhin nur E-Mail, ID, Rolle und Status. Die Betreiberrolle erscheint nicht in der Liste; sie ist für die Kontoverwaltung ohne Belang.

## D7 Einladungslink im Fragment

Der Server erzeugt `/accept-invitation#token=<token>`. Browser senden das Fragment nie an einen Server. Öffnet jemand den Link ohne App, fragt Safari nur `GET /accept-invitation` an. Der Host-Caddy, der auch Dienste anderer Anwendungen trägt, liegt außerhalb dieses Repos; ob er Query-Strings protokolliert, lässt sich hier nicht sicherstellen. Das Fragment macht die Frage gegenstandslos.

Die App liest Token aus dem Fragment (`token=`), aus der alten Query-Form (`?token=`) und als reinen Code. Bereits verschickte Links bleiben damit über Einfügen nutzbar.

## D8 Universal Link und Hinweisseite im Edge

Die `apple-app-site-association` bekommt zusätzlich:

```json
"applinks": {"details": [{"appIDs": ["Q7GTYQ282F.xyz.markfort.gainer"], "components": [{"/": "/accept-invitation"}]}]}
```

`webcredentials` bleibt unverändert. Die App bekommt `applinks:gainer.markfort.xyz` in `Runner.entitlements`. Das Provisioning-Profil gewährt Associated Domains bereits (für Passkeys); neue Profile sind nicht nötig.

`handle /accept-invitation` im Caddyfile antwortet mit einer kurzen statischen HTML-Seite (`lang="de"`, `<title>`, `charset`): „Öffne diesen Link auf dem iPhone mit installierter Gainer-App (TestFlight).“ Sie enthält kein Script und kein Inline-Style, damit die Standard-CSP `default-src 'none'` gilt, und gibt nichts aus der URL wieder. Die Seite steht inline im Caddyfile; eine eigene Datei im Image lohnt für vier Zeilen nicht.

Apple lädt die `apple-app-site-association` über sein CDN und cacht sie. Reihenfolge: zuerst Edge und Backend ausrollen, dann den App-Build verteilen. Der Universal Link lässt sich nur auf einem physischen iPhone mit signiertem Build prüfen (siehe tasks, Abschnitt nach dem Deployment).

## D9 Deeplink in der App ohne neue Abhängigkeit

Flutter hat Deeplinking auf iOS seit 3.27 standardmäßig an; `FlutterSceneDelegate` reicht `NSUserActivity.webpageURL` als `pushRouteInformation` an das Framework, beim Kaltstart nach dem ersten Frame. `Info.plist` setzt `FlutterDeepLinkingEnabled` ausdrücklich auf `true`, damit das nicht an einem Standardwert hängt. Ein Paket wie `app_links` ist nicht nötig: Es müsste Flutters Behandlung abschalten und brächte eigenen nativen Code für einen einzigen Pfad.

`_GainerMobileAppState` ist bereits `WidgetsBindingObserver` und meldet sich in `initState` an, also vor dem `WidgetsApp` des `CupertinoApp`. Seine `didPushRouteInformation` sieht den Link deshalb zuerst. Für Einladungslinks antwortet sie `true`; sonst würde `WidgetsApp` den Pfad per `pushNamed` öffnen, scheitern und den Fehler samt Token ins Gerätelog schreiben. Andere Links (`gainer://…`) laufen unverändert weiter.

Erkannt wird nur:

- `https` mit genau dem Host der konfigurierten API und dem Pfad `/accept-invitation`, oder
- die reine Pfadform `/accept-invitation…` ohne Schema und Host.

Andere Hosts und Schemata (auch `gainer://accept-invitation`) zählen nicht, weil jede App ein eigenes Schema öffnen kann. Ein Link ohne Token (etwa mit abgeschnittenem Fragment) wird beantwortet, öffnet aber nichts.

Kaltstart über eine Startroute (`defaultRouteName`) ist auf iOS nicht der übliche Weg, wird aber ebenso abgefangen: Der Zustand liest die Startroute in `initState`, und `CupertinoApp` baut seine erste Route über `onGenerateInitialRoutes` immer als Startseite. So entsteht nie ein Navigationsfehler, der die Route nennt.

## D10 Verhalten nach dem Öffnen

Der Link setzt in `MobileAuthController` ein ausstehendes Einladungstoken (`pendingInvitationToken`). Keine Annahme ohne Passwort (Spec `ios-app`, „Einladung in der App öffnen“).

- **Niemand angemeldet:** `AuthScreen` wechselt in „Einladung annehmen“, füllt das Token ein und zeigt „Einladungslink erkannt. Lege dein Passwort fest.“
- **Jemand angemeldet:** Die Shell fragt „Einladung annehmen?“ mit dem Hinweis, dass die App dafür von diesem Konto abmeldet und dessen Einträge auf dem Gerät bleiben. „Abmelden“ (rot) meldet ab und öffnet die Einladung, „Abbrechen“ verwirft den Link. Die App wechselt nie still das Konto; das hält die Anforderung „Lokale Trennung auf gemeinsam genutzten Geräten“ ein, weil der Abmeldepfad derselbe ist wie bei „Mehr → Abmelden“.
- **App startet noch:** Das Token wartet, bis der Startzustand feststeht.

## D11 Annahme liefert die Session

`AcceptInvitationRequest` bekommt `bool StartSession = false` und `string? DeviceName = null`. Mit `StartSession = true` startet der Controller nach erfolgreicher Annahme über `DeviceSignIn` eine Geräte-Session und antwortet mit 200 und `TokenResponse`, genau wie `POST /auth/login`. Ohne das Feld antwortet er wie bisher mit 204. So bleiben ältere App-Builds unverändert, und der OpenAPI-Vergleich meldet keinen entfernten Status.

`IAccountInvitationService.AcceptAsync` liefert dafür `AccountInvitationAcceptance(Result, AccountId)`.

Die App schickt `startSession: true`. Mit Tokens bestätigt sie die Session wie beim Login (`getSession`, Checkpoint im Schlüsselbund) und öffnet das Konto. Antwortet ein älterer Server mit 204, zeigt sie wie bisher „Melde dich jetzt an“. Dasselbe gilt, wenn nach erhaltenen Tokens die Bestätigung der Session scheitert: Das Token ist dann verbraucht, ein erneuter Versuch mit dem Link liefe ins Leere. Ein automatisches Passkey-Angebot gibt es in der App nicht; Passkeys bleiben unter „Mehr → Passkeys“.

## D12 Rolle in der App aktuell halten

`AccountScope` hält `accountOperator` als `ValueNotifier<bool>`, gestartet mit `session.isAccountOperator`. `MobileAuthController.refreshAccountRole()` lädt `GET /auth/session` und setzt den Wert, wenn das Konto noch dasselbe ist. Das Konto wird dafür nicht neu geöffnet (`MobileShell` hängt am Schlüssel `userId:generation`).

Auslöser: Rückkehr in den Vordergrund, eigene Rollenänderung in der Kontoverwaltung und ein 403 eines Admin-Endpunkts. „Mehr“ zeigt die Zeile „Kontoverwaltung“ über einen `ValueListenableBuilder`. Verliert man die Rolle in der offenen Kontoverwaltung, schließt sie sich.

## D13 Kontoverwaltung in der App

Jede Zeile zeigt E-Mail und darunter Rolle und Status („Admin · Aktiv“, „Aktiv“, „Ausstehend“, „Deaktiviert“). Ausstehende Konten zeigen keinen Schalter, weil Aktivieren vor der Annahme nichts bewirkt. Antippen eines aktiven Kontos öffnet ein Kontext-Sheet mit „Zum Admin machen“ oder „Adminrechte entziehen“ (rot, mit Rückfrage). Für das eigene Konto heißt die Aktion „Adminrechte abgeben“ und ist deaktiviert, solange kein anderer aktiver Admin existiert; der Hinweis nennt den Grund. Fehler `last_account_operator` und `account_not_active` erscheinen als verständlicher Text.

## D14 Kein MCP-Tool

Kontoverwaltung ändert Identitätsdaten anderer Personen und gehört nicht in die Hände verbundener Assistenten. Die Admin-Policy verlangt ein App-Token. Das ist eine bewusste Ausnahme zur Regel, dass der Connector alles lesen kann, was die App zeigt; sie steht in der Anforderung „Begrenzte Betreiberfunktionen“.

## D15 Tests

- Integrationstests (Postgres) mit mindestens zwei Nutzern: Befördern, Entziehen, nicht aktive Konten, letzter Admin beim Entziehen und Deaktivieren, sofortige Wirkung trotz gültigem Token, Liste mit Rolle und Status, Accept mit und ohne Session, Fragment-Link, gleichzeitige gegenseitige Herabstufung (D5).
- Migrationstest: leere Datenbank bis zur vorherigen Migration, `AccountOperator` anlegen, Migration anwenden, `AccountOwner` prüfen.
- Provisioner vergibt beide Rollen; `--apply-exercise-muscles` lehnt einen Admin ohne Betreiberrolle ab.
- App: Parser für Links und eingefügte Codes, Widget-Tests gegen das echte `GainerMobileApp` mit `pushRouteInformation` (volle URL und Pfadform) und Startroute, Abfrage bei angemeldetem Konto, Annahme mit Session, Kontoverwaltung mit Rollen.
- Edge: CI-Smoke-Test prüft `applinks` und die Hinweisseite.

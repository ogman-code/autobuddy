# AutoBuddy

Digitaler Autoassistent für Android und iOS: Garage, Kilometerstand, Fahrtenbuch, Wartung und Kosten. Funktioniert offline und ohne Konto; mit Supabase zusätzlich mit Konto und Abgleich zwischen Geräten.

- [PROGRESS.md](PROGRESS.md): was funktioniert, was geprüft ist und was nicht
- [TASKS.md](TASKS.md): offene Aufgaben je Entwicklungsphase
- [ARCHITECTURE.md](ARCHITECTURE.md): Entscheidungen und ihre Gründe

## Voraussetzungen

| Werkzeug | Version |
|---|---|
| Flutter | 3.50.3 stable (Dart 3.14) |
| JDK | 17 oder 21 |
| Android SDK | Platform 37.0, Build-Tools 36, NDK 28.2.13676358 |
| Node.js | ab 20, nur für die Datenbanktests |
| Xcode | nur auf dem Mac, für iOS |

Auf dem Entwicklungsrechner liegt Flutter unter `D:\flutter`. Für neue Terminals `D:\flutter\bin` in den PATH aufnehmen. In VS Code die Erweiterung „Flutter“ installieren.

## Starten

```sh
flutter pub get
flutter run
```

Ohne weitere Konfiguration läuft die App im Gastmodus.

Nach Änderungen an Tabellen in `lib/core/database/app_database.dart`:

```sh
dart run build_runner build
```

Texte stehen in `lib/l10n/app_*.arb`, Vorlage ist `app_de.arb`. `flutter gen-l10n` erzeugt den Code; `flutter run` erledigt das automatisch.

## Cloud-Konto einrichten (Supabase)

1. Projekt auf supabase.com anlegen, Region in der EU.
2. Migration einspielen:
   ```sh
   npx supabase login
   npx supabase link --project-ref <projekt-ref>
   npx supabase db push
   npx supabase functions deploy delete-account
   ```
3. Im Dashboard unter Authentication, URL Configuration die Adresse `de.autobuddy.autobuddy://login-callback` als Redirect URL eintragen und die E-Mail-Bestätigung eingeschaltet lassen.
4. Für Apple und Google die Anbieter unter Authentication, Providers aktivieren und die dort genannten Zugangsdaten hinterlegen. Ohne diesen Schritt schlagen die beiden Schaltflächen fehl.
5. `.env.example` nach `.env` kopieren, URL und Publishable Key eintragen und starten:
   ```sh
   flutter run --dart-define-from-file=.env
   ```

`.env` ist von Git ausgeschlossen. Der `service_role`-Schlüssel gehört weder in diese Datei noch in die App.

## Tests

```sh
flutter analyze
flutter test                              # Logik, Datenbank, Sync, Oberfläche
cd supabase/tests && npm install && npm test   # Zugriffsrechte und Schema
```

Screenshots mit Demo-Daten nach `docs/screenshots` rendern:

```sh
flutter test tool/screenshots_test.dart --update-goldens
```

## Bauen

```sh
flutter build apk --debug
flutter build appbundle --dart-define-from-file=.env   # vorher Signierung einrichten
flutter build ipa --dart-define-from-file=.env         # nur auf dem Mac
```

Für Builds auf ein iPhone `ios/Flutter/Signing.xcconfig` mit der Zeile `DEVELOPMENT_TEAM = <Team-ID>` anlegen. Die Datei ist von Git ausgeschlossen und gilt für App und Widget.

Release-Builds sind derzeit mit dem Debug-Schlüssel signiert und so nicht für den Play Store geeignet.

Die App-ID `de.autobuddy.autobuddy` ist vorläufig. Nach der ersten Veröffentlichung lässt sie sich nicht mehr ändern.

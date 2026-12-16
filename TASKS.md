# Roadmap und Aufgaben

`[x]` umgesetzt und automatisiert getestet · `[~]` umgesetzt, aber noch nicht unter echten Bedingungen geprüft · `[ ]` offen

## Phase 1: Grundlage

- [x] Flutter-Projekt, Architektur, strenge Analyse
- [x] Designsystem hell und dunkel, Navigation mit fünf Bereichen
- [x] Sechs Sprachen, km und Meilen, fünf Währungen
- [x] Onboarding mit Zustimmung, Gastmodus
- [x] Datenbankschema mit 24 Tabellen, RLS und Tests
- [~] Registrierung, Anmeldung, Passwort-Reset, E-Mail-Bestätigung (braucht Supabase-Projekt)
- [~] Anmeldung mit Apple und Google über den Browser (braucht Anbieter-Zugangsdaten)
- [ ] Nativer „Sign in with Apple“-Dialog unter iOS

## Phase 2: MVP

- [x] Garage mit mehreren Fahrzeugen, Fahrzeugprofil
- [x] Dashboard mit Fahrzeugbild als Hintergrund (eigenes Foto oder Zeichnung in Wagenfarbe)
- [x] Kilometerstand, Korrektur, Historie
- [x] Wartungen nach Datum, Strecke oder beidem, Historie
- [x] Kosten, wiederkehrende Kosten, Tank- und Ladebuch, Verbrauch, Diagramme
- [x] Manuelles Fahrtenbuch mit Filter, Monats- und Jahressumme
- [x] Lokale Speicherung, Datenexport (JSON), Datenlöschung
- [x] Sichern und Wiederherstellen per Datei, mit Fotos, ohne GPS-Verläufe
- [~] Fahrzeugfoto (Kamera nur auf dem Gerät prüfbar)
- [~] Lokale Erinnerungen (Planung getestet, Zustellung nur auf dem Gerät prüfbar)

## Phase 3: Tracking

- [x] Zustandsautomat, GPS-Filter, Zuordnungslogik
- [x] Unbestätigte Fahrten mit Rückfrage
- [x] Wiederherstellung nach Abbruch
- [x] Sync-Logik mit Konfliktbehandlung (gegen simulierten Server)
- [~] GPS-Aufzeichnung nach manuellem Start, auch bei gesperrtem Bildschirm
- [ ] Testfahrten auf echten Android- und iOS-Geräten, Schwellenwerte justieren
- [ ] Android: Activity Recognition und Bluetooth-Verbindungen als native Auslöser
- [~] iOS: Erkennung über Significant Location Change, Parkplatz-Region und Core Motion (ohne Testfahrt)
- [ ] iOS: Auto über Bluetooth oder CarPlay wiedererkennen
- [ ] Bildschirm „Was kann mein Gerät?“ (Capability-Erkennung) und Geräte koppeln
- [ ] Hintergrund-Standort: Store-Begründung und Einwilligungsdialog
- [ ] Vom Hersteller erzwungene Akku-Sparmodi erkennen und erklären

## Phase 4: Erweiterte Funktionen

- [ ] AutoBuddy AI über Edge Function mit Kontingent und Kostenbremse, Schaltfläche in der App
- [ ] Warnleuchten-Scanner
- [~] Fahrzeugakte auf dem Gerät, Dokumentenscanner unter iOS, Verkaufsmappe als PDF (Scanner nur auf dem Gerät prüfbar)
- [ ] Fahrzeugakte mit dem Konto abgleichen (Bucket und Policies sind angelegt, Dokumentdatum fehlt auf dem Server)
- [~] OCR für Tacho und Belege unter iOS, auf dem Gerät
- [ ] OCR für Android
- [ ] Parkplatz-Finder
- [ ] Fahrtenbuch als PDF und CSV exportieren

- [x] Monats- und Jahresrückblick, als Bild teilbar
- [~] iOS-Widget für Home- und Sperrbildschirm (ab iOS 17)
- [~] Live-Aktivität und Dynamic Island während der Fahrt (ab iOS 17)
- [ ] Widget für Android

## Phase 5: Monetarisierung

- [ ] RevenueCat, Webhook, Paywall, Wiederherstellung, Sandbox-Tests
- [ ] Free- und Premium-Grenzen durchsetzen (bis dahin sind alle Funktionen frei)

## Phase 6: Fahrzeuganbindung

- [ ] OBD2 nur lesend, Tests mit echten Adaptern
- [ ] Provider-Schnittstelle und offizielle Hersteller-APIs
- [ ] SmartTag

## Phase 7: Veröffentlichung

- [x] App-Icon und Startbildschirm (`swift tool/icons.swift`)
- [ ] Release-Signierung, endgültige App-ID
- [x] iOS-Build auf dem Mac
- [ ] Server-Push über FCM und APNs
- [ ] Rechtstexte anwaltlich prüfen und übersetzen
- [ ] Übersetzungen durch Muttersprachler prüfen
- [ ] Store-Einträge, Datenschutzangaben, TestFlight, Internal Testing

# Entwicklungsstand

Stand: 15.12.2026, Version 0.1.0

Phase 1 und 2 sind umgesetzt, aus Phase 3 der Tracking-Kern und die GPS-Aufzeichnung nach manuellem Start. **Die App ist nicht produktionsreif:** Sie lief auf einem iPhone, aber noch ohne Testfahrten, noch auf keinem Android-Gerät und noch nie gegen ein echtes Supabase-Projekt.

## Geprüft

| Was | Wie |
|---|---|
| 144 Flutter-Tests | Logik, lokale Datenbank, Sicherung, Sync, Aufzeichnung, Nutzerabläufe, große Schrift auf kleinem Display in 6 Sprachen |
| 10 Swift-Tests | Beginn und Ende erkannter Fahrten, Scans und Zusammenfügen von PDF-Dateien, im iOS-Simulator |
| 18 Datenbanktests | Migration und Zugriffsrechte auf PostgreSQL (PGlite) |
| `flutter analyze` | keine Befunde |
| Edge Function `delete-account` | nur Typprüfung, nicht ausgeführt |
| iOS-Release-Build | gebaut und auf einem iPhone 15 Pro Max gestartet |
| Android-Debug-Build | erfolgreich gebaut, nicht auf einem Gerät gestartet |

## Pflichtszenarien aus dem Konzept

| Nr. | Szenario | Stand |
|---|---|---|
| 1 | Eigenes Fahrzeug, 50 km | automatisiert getestet |
| 2–4 | Bus, Zug, fremdes Auto | automatisiert getestet |
| 5 | Unsichere Erkennung | automatisiert getestet |
| 6 | Bluetooth-Abriss | Logik getestet, kein echtes Bluetooth |
| 7 | Internet fällt aus | gegen simulierten Server getestet |
| 8 | GPS-Sprünge | mit simulierten Punkten getestet |
| 9 | Kilometerstandkorrektur | automatisiert getestet |
| 10 | Fahrt mehrfach synchronisiert | App und Datenbank getestet |
| 11 | OBD2 und GPS überschneiden sich | Logik getestet, kein echtes OBD2 |
| 12 | Standort entzogen | simuliert getestet |
| 13 | Mehrere Fahrzeuge in Reichweite | Logik getestet, kein echtes Bluetooth |

## Nur auf echten Geräten prüfbar

- GPS-Aufzeichnung bei gesperrtem Bildschirm, Genauigkeit gegen den Tacho, Akkuverbrauch
- Verhalten unter Akku-Sparmodi, besonders Samsung, Xiaomi, Huawei
- Zustellung der Erinnerungen, auch nach einem Neustart
- Kamera und Fotoauswahl, Teilen von Datenexport und Sicherung, Auswahl der Sicherungsdatei
- Rücksprung aus E-Mail-Links und Anmeldung mit Apple und Google
- Live-Aktivität und Widget während einer echten Fahrt

## Bekannte Einschränkungen

- Fahrzeugakte: Dokumentenscanner und Vorschau sind auf dem Gerät noch nicht geprüft. Dokumente werden nicht mit dem Konto abgeglichen.
- Automatische Fahrterkennung nur unter iOS und noch ohne Testfahrt. Die ersten paar hundert Meter können fehlen.
- Der KI-Assistent fehlt. Eine Schaltfläche ohne Funktion gibt es bewusst nicht.
- Fahrzeugfotos und GPS-Verläufe werden nicht zwischen Geräten abgeglichen.
- Kilometerbasierte Erinnerungen plant die App für den nächsten Morgen, sobald weniger als 1.000 km fehlen.
- Einstellungen gelten je Gerät und werden nicht abgeglichen.
- Rechtstexte sind Entwürfe und nur auf Deutsch vorhanden. Die Übersetzungen der Oberfläche hat noch kein Muttersprachler geprüft.

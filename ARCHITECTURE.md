# Architektur

## Aufbau

```
lib/
  app/                 Router, App-Gerüst
  core/                Datenbank, Sync, Design, Formatierung, gemeinsame Widgets
  features/<name>/
    domain/            reine Dart-Logik, ohne Flutter und Datenbank
    data/              Repositories, Plattformzugriffe, Riverpod-Provider
    presentation/      Bildschirme
supabase/
  migrations/          PostgreSQL-Schema mit RLS
  functions/           Edge Functions
  tests/               Sicherheitstests
```

Abhängigkeiten zeigen nach innen: `presentation → data → domain`. Plattformdienste (GPS, Benachrichtigungen, Konto, Server) liegen hinter Schnittstellen und werden in Tests ersetzt.

**Abweichung von strenger Clean Architecture:** Die von Drift erzeugten Zeilenklassen dienen zugleich als Modelle für die Oberfläche. Eigene Entitäten gibt es nur, wo gerechnet wird (`CountedTrip`, `CostEntry`, `MaintenancePlan` und andere). Eine vollständige zweite Modellschicht wäre reine Kopierarbeit.

## Kilometerstand: abgeleitet statt fortgeschrieben

`Kilometerstand = letzte Tachoablesung + bestätigte Fahrten seit dieser Ablesung`

Der geschätzte Stand wird nirgends gespeichert (`OdometerCalculator`). Folgen:

- Eine mehrfach synchronisierte Fahrt zählt einmal, denn sie hat dieselbe ID.
- Überschneiden sich GPS und OBD2, zählt je Zeitabschnitt nur die genauere Quelle.
- Korrigieren, Ablehnen und Löschen wirken sofort und sind umkehrbar.
- Fahrten vor der letzten Ablesung zählen nicht, weil der Tacho sie schon enthält.

## Fahrterkennung

`TrackingStateMachine` ist ein reiner Zustandsautomat: Ereignisse hinein (Position, Fahrzeugsignal, Aktivität, Zeit, Nutzer), Zustände und abgeschlossene Fahrten heraus.

Automatisch zugeordnet wird nur, wenn der Sender genau eines eigenen Fahrzeugs über mindestens 60 % der Strecke sichtbar war, kein zweites Fahrzeug 20 % erreicht und keine Rad- oder Fußbewegung überwiegt. Alles andere wird nachgefragt. Tempo und Bewegungsart allein reichen nie, weil Bus, Bahn und fremde Autos genauso aussehen.

Heute speisen nur GPS und der Nutzer den Automaten. Bluetooth, BLE, SmartTag und Activity Recognition docken über `VehicleSignal` und `ActivityChanged` an, ohne dass sich die Logik ändert.

**Aufzeichnung:** Der Nutzer startet im Vordergrund. Dadurch genügt „Beim Verwenden der App“: Android hält die Messung über einen Foreground Service, iOS über den Hintergrundmodus mit sichtbarer Anzeige. `ACCESS_BACKGROUND_LOCATION` wird nicht angefordert. Jeder Punkt landet sofort in der Datenbank; nach einem Abbruch entsteht beim nächsten Start eine unbestätigte Fahrt.

## Offline und Sync

Die lokale SQLite-Datenbank ist die einzige Quelle der Oberfläche. `SyncEngine` gleicht im Hintergrund ab:

- Geräte vergeben UUIDs, Hochladen ist ein Upsert und damit wiederholbar.
- Konflikte: Die spätere Änderung gewinnt, je Datensatz. Der Server setzt das per Trigger durch und begrenzt vorgehende Geräteuhren.
- Löschungen reisen als `deleted_at`. `purge_deleted_rows` räumt nach 180 Tagen auf und muss zeitgesteuert eingerichtet werden.
- Fotos und GPS-Punkte bleiben auf dem Gerät.

Grenze: Ändern zwei Geräte offline verschiedene Felder desselben Datensatzes, überlebt nur die spätere Fassung.

`test/data/schema_contract_test.dart` stellt sicher, dass App- und Serverschema zusammenpassen.

## Sicherheit

- RLS auf allen Tabellen, Rechte werden zuerst entzogen und dann einzeln vergeben.
- Fremdschlüssel enthalten `user_id`: Niemand kann Daten an ein fremdes Fahrzeug hängen.
- `subscriptions`, `ai_*` und `vehicle_integrations` sind für Clients nicht beschreibbar. Maßgeblich für Premium ist `is_premium()` auf dem Server.
- Sitzungstoken liegen in Keychain beziehungsweise Keystore. Android-Backups der App-Daten sind abgeschaltet.
- Einwilligungen sind unveränderliche Nachweise.
- Die lokale Datenbank ist durch die App-Sandbox geschützt, aber nicht zusätzlich verschlüsselt.

## Einheiten

Strecken in Metern, Beträge in der kleinsten Währungseinheit, Zeiten in UTC. Kalenderdaten werden auf 12 Uhr Ortszeit gelegt, damit sie bei Reisen nicht auf den Vortag rutschen. Umgerechnet wird nur in `Formatters`.

## Bibliotheken

| Zweck | Paket |
|---|---|
| Zustand, Navigation | flutter_riverpod, go_router |
| Lokale Datenbank | drift |
| Backend | supabase_flutter |
| Standort | geolocator |
| Erinnerungen | flutter_local_notifications |
| Diagramme | fl_chart |

`material_ui` ist seit Flutter 3.47 der offizielle Nachfolger von `package:flutter/material.dart`.

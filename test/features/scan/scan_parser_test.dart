import 'package:autobuddy/features/scan/domain/scan_parser.dart';
import 'package:flutter_test/flutter_test.dart';

// Unveränderte Ausgabe der iOS-Texterkennung für erzeugte Testbilder.
// „42,61 l“ kommt dort als „42,61 1“ an.
const _receipt = [
  ScanLine("MUSTER TANKSTELLE", x: 0.179, y: 0.077, height: 0.052),
  ScanLine("Hauptstr. 12, 80331 Muenchen", x: 0.120, y: 0.155, height: 0.042),
  ScanLine("Datum 12.12.2026", x: 0.059, y: 0.269, height: 0.032),
  ScanLine("17:45", x: 0.452, y: 0.269, height: 0.028),
  ScanLine("Saeule 4 Super E10", x: 0.059, y: 0.350, height: 0.034),
  ScanLine("42,61 1", x: 0.059, y: 0.416, height: 0.042),
  ScanLine("1,699 EUR/1 72,39 A", x: 0.458, y: 0.408, height: 0.047),
  ScanLine("Gesamtbetrag EUR", x: 0.059, y: 0.521, height: 0.042),
  ScanLine("72,39", x: 0.747, y: 0.516, height: 0.048),
  ScanLine("Netto 19%", x: 0.059, y: 0.625, height: 0.030),
  ScanLine("MwSt 19%", x: 0.059, y: 0.674, height: 0.031),
  ScanLine("60,83", x: 0.255, y: 0.626, height: 0.040),
  ScanLine("11,56", x: 0.272, y: 0.674, height: 0.039),
  ScanLine("Girocard 72,39", x: 0.058, y: 0.764, height: 0.048),
  ScanLine("Terminal-ID 60123456", x: 0.058, y: 0.828, height: 0.039),
];
const _dash = [
  ScanLine("12:45", x: 0.076, y: 0.086, height: 0.054),
  ScanLine("21,5°C", x: 0.775, y: 0.079, height: 0.080),
  ScanLine("120", x: 0.199, y: 0.391, height: 0.060),
  ScanLine("3000", x: 0.775, y: 0.409, height: 0.045),
  ScanLine("TRIP 345.6 km", x: 0.350, y: 0.712, height: 0.060),
  ScanLine("85231 km", x: 0.340, y: 0.819, height: 0.072),
];

List<ScanLine> _rows(List<String> rows) => [
  for (final (i, r) in rows.indexed) ScanLine(r, x: 0, y: i * .05),
];

void main() {
  final now = DateTime(2026, 12, 16, 10);
  ReceiptScan parse(List<String> rows, {bool monthFirst = false}) =>
      ReceiptParser.parse(_rows(rows), now: now, monthFirst: monthFirst);

  test('Tankbeleg aus der echten Texterkennung', () {
    final s = ReceiptParser.parse(_receipt, now: now);
    expect(s.amount, 72.39);
    expect(s.quantity, 42.61);
    expect(s.unit, 'l');
    expect(s.date, DateTime(2026, 12, 12, 12));
  });

  test('Bezeichnung und Betrag kommen in eine Zeile', () {
    expect(scanRows(_receipt), contains('Gesamtbetrag EUR 72,39'));
  });

  test('Ladebeleg mit kWh', () {
    final s = parse(['Energie 31,480 kWh', '0,59 EUR/kWh', 'Gesamt 18,57 €']);
    expect((s.quantity, s.unit, s.amount), (31.48, 'kWh', 18.57));
  });

  test('Parkbeleg ohne Menge, Steuer und Rückgeld zählen nicht', () {
    final s = parse([
      'Parkhaus Mitte',
      'MwSt gesamt 0,72',
      'Summe 4,50',
      'Gegeben 10,00',
      'Rückgeld 5,50',
    ]);
    expect((s.amount, s.quantity), (4.5, null));
  });

  test('Betrag unter der Bezeichnung, Tausenderpunkt', () {
    expect(parse(['Rechnungsbetrag', '1.234,50 EUR']).amount, 1234.5);
    expect(parse(['Total', r'$1,234.50']).amount, 1234.5);
  });

  test('ohne klare Angabe bleibt alles leer', () {
    expect(parse(['Vielen Dank', '3,99', '7,49']).isEmpty, isTrue);
    expect(parse([]).isEmpty, isTrue);
  });

  test('Datum: Reihenfolge je Land, nichts Künftiges oder Unmögliches', () {
    expect(parse(['03/04/2026']).date, DateTime(2026, 4, 3, 12));
    expect(
      parse(['03/04/2026'], monthFirst: true).date,
      DateTime(2026, 3, 4, 12),
    );
    expect(parse(['24.12.2026']).date, isNull);
    expect(parse(['31.02.2026']).date, isNull);
  });

  group('Tacho', () {
    test('Gesamtstand statt Uhrzeit, Tempo und Tageskilometer', () {
      expect(OdometerParser.parse(_dash), 85231);
      expect(
        OdometerParser.parse(_dash, atLeast: 84000, expected: 85100),
        85231,
      );
    });
    test('unter der letzten Ablesung ist kein Treffer', () {
      expect(
        OdometerParser.parse(_dash, atLeast: 90000, expected: 90500),
        isNull,
      );
    });
    test('gruppierte Ziffern', () {
      expect(OdometerParser.parse(_rows(['85 231 km'])), 85231);
      expect(OdometerParser.parse(_rows(['85.231'])), 85231);
    });
  });
}

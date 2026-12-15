import 'package:autobuddy/features/mileage/domain/odometer_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

final _day = DateTime.utc(2026, 3, 1);

OdometerReading _reading(double km, {int day = 0, String id = 'r'}) =>
    OdometerReading(
      id: '$id$day',
      readingM: (km * 1000).round(),
      recordedAt: _day.add(Duration(days: day)),
      source: MileageSource.manual,
    );

CountedTrip _trip(
  String id,
  double km, {
  int day = 1,
  int startHour = 8,
  int hours = 1,
  MileageSource source = MileageSource.gps,
}) {
  final start = _day.add(Duration(days: day, hours: startHour));
  return CountedTrip(
    id: id,
    startedAt: start,
    endedAt: start.add(Duration(hours: hours)),
    distanceM: (km * 1000).round(),
    source: source,
  );
}

double? _km(List<OdometerReading> r, List<CountedTrip> t) {
  final e = OdometerCalculator.estimate(readings: r, trips: t);
  return e == null ? null : e.estimatedM / 1000;
}

void main() {
  test('ohne Ablesung gibt es keine Schätzung', () {
    expect(_km([], [_trip('a', 50)]), isNull);
  });

  test('10.000 km plus 50 km ergibt 10.050 km', () {
    expect(_km([_reading(10000)], [_trip('a', 50)]), 10050);
  });

  test('dieselbe Fahrt mehrfach synchronisiert zählt einmal', () {
    expect(_km([_reading(10000)], [_trip('a', 50), _trip('a', 50)]), 10050);
  });

  test('GPS und OBD2 für dieselbe Fahrt: OBD2 zählt, GPS nicht zusätzlich', () {
    final gps = _trip('gps', 50);
    final obd = _trip('obd', 49.2, source: MileageSource.obd);
    expect(_km([_reading(10000)], [gps, obd]), 10049.2);
    expect(_km([_reading(10000)], [obd, gps]), 10049.2);
  });

  test('teilweise Überschneidung: nur der nicht abgedeckte Teil zählt', () {
    final gps = _trip('gps', 100, hours: 2); // 8 bis 10 Uhr
    final obd = _trip('obd', 45, source: MileageSource.obd); // 8 bis 9 Uhr
    expect(_km([_reading(10000)], [gps, obd]), 10095);
  });

  test('Fahrten vor der letzten Ablesung sind darin schon enthalten', () {
    expect(
      _km([_reading(10000), _reading(10060, day: 5)], [_trip('a', 50)]),
      10060,
    );
  });

  test('Korrektur nach unten gilt, spätere Fahrten zählen weiter dazu', () {
    expect(
      _km(
        [_reading(10000), _reading(9900, day: 5)],
        [_trip('a', 50), _trip('b', 20, day: 6)],
      ),
      9920,
    );
  });

  test('Ablesung mitten in der Fahrt: nur der Rest zählt', () {
    final mid = OdometerReading(
      id: 'm',
      readingM: 10025000,
      recordedAt: _day.add(const Duration(days: 1, hours: 8, minutes: 30)),
      source: MileageSource.manual,
    );
    expect(_km([_reading(10000), mid], [_trip('a', 50)]), 10050);
  });

  test('gefahrene Strecke im Zeitraum', () {
    final trips = [_trip('a', 50), _trip('b', 30, day: 2)];
    expect(
      OdometerCalculator.distanceBetween(
        trips,
        from: _day.add(const Duration(days: 2)),
      ),
      30000,
    );
  });
}

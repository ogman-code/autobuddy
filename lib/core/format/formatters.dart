import 'package:intl/intl.dart';

const metersPerMile = 1609.344;

/// Reines Kalenderdatum. Mittags gespeichert, damit es auch nach einem
/// Zeitzonenwechsel auf demselben Tag liegt.
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day, 12);

/// Nationale Eingabe in eine Zahl umwandeln. `1.234` ist im Deutschen
/// eintausend, im Englischen eins Komma zwei. `null` bei ungültiger Eingabe.
double? parseLocalizedNumber(String input, String locale) {
  final text = input.replaceAll(RegExp(r"[\s  '’]"), '');
  if (!RegExp(r'^\d[\d.,]*$').hasMatch(text)) return null;
  final lastDot = text.lastIndexOf('.');
  final lastComma = text.lastIndexOf(',');
  String? decimal;
  if (lastDot >= 0 && lastComma >= 0) {
    decimal = lastDot > lastComma ? '.' : ',';
  } else if (lastDot >= 0 || lastComma >= 0) {
    final sep = lastDot >= 0 ? '.' : ',';
    final parts = text.split(sep);
    final isGroup =
        parts.length > 2 ||
        (parts.last.length == 3 &&
            sep == NumberFormat.decimalPattern(locale).symbols.GROUP_SEP);
    if (!isGroup) decimal = sep;
  }
  if (decimal != null && decimal.allMatches(text).length > 1) return null;
  final buffer = StringBuffer();
  for (final c in text.split('')) {
    if (c == decimal) {
      buffer.write('.');
    } else if (c != '.' && c != ',') {
      buffer.write(c);
    }
  }
  return double.tryParse(buffer.toString());
}

/// Formatiert Werte nach Sprache, Einheit und Währung des Nutzers.
///
/// Intern gelten immer Meter, kleinste Währungseinheit und UTC.
class Formatters {
  Formatters({
    required this.locale,
    required this.useMiles,
    required this.currency,
  });

  final String locale;
  final bool useMiles;
  final String currency;

  double get metersPerUnit => useMiles ? metersPerMile : 1000;
  String get distanceUnit => useMiles ? 'mi' : 'km';
  String get speedUnit => useMiles ? 'mph' : 'km/h';

  late final NumberFormat _integer = NumberFormat.decimalPatternDigits(
    locale: locale,
    decimalDigits: 0,
  );
  late final NumberFormat _one = NumberFormat.decimalPatternDigits(
    locale: locale,
    decimalDigits: 1,
  );

  /// Tachostand in ganzen Einheiten, ohne Einheit.
  String odometerValue(int meters) =>
      _integer.format((meters / metersPerUnit).round());
  String odometer(int meters) => '${odometerValue(meters)} $distanceUnit';

  String distance(int meters) =>
      '${_one.format(meters / metersPerUnit)} $distanceUnit';

  String speed(double metersPerSecond) =>
      '${_integer.format(metersPerSecond * 3600 / metersPerUnit)} $speedUnit';

  String decimal(double value, {int digits = 1}) =>
      NumberFormat.decimalPatternDigits(
        locale: locale,
        decimalDigits: digits,
      ).format(value);

  int _minorDigits(String code) =>
      NumberFormat.simpleCurrency(name: code).decimalDigits ?? 2;

  int _minorFactor(String code) {
    var f = 1;
    for (var i = 0; i < _minorDigits(code); i++) {
      f *= 10;
    }
    return f;
  }

  String money(int minor, {String? code, bool compact = false}) {
    final c = code ?? currency;
    final value = minor / _minorFactor(c);
    return NumberFormat.simpleCurrency(
      locale: locale,
      name: c,
      decimalDigits: compact ? 0 : null,
    ).format(value);
  }

  /// Betrag als bearbeitbarer Text ohne Symbol.
  String moneyInput(int minor, {String? code}) {
    final c = code ?? currency;
    final f = NumberFormat.decimalPatternDigits(
      locale: locale,
      decimalDigits: _minorDigits(c),
    )..turnOffGrouping();
    return f.format(minor / _minorFactor(c));
  }

  int? parseMoney(String text, {String? code}) {
    final v = parseLocalizedNumber(text, locale);
    return v == null ? null : (v * _minorFactor(code ?? currency)).round();
  }

  int? parseDistance(String text) {
    final v = parseLocalizedNumber(text, locale);
    return v == null ? null : (v * metersPerUnit).round();
  }

  String distanceInput(int meters, {int digits = 0}) {
    final f = NumberFormat.decimalPatternDigits(
      locale: locale,
      decimalDigits: digits,
    )..turnOffGrouping();
    return f.format(meters / metersPerUnit);
  }

  double? parseNumber(String text) => parseLocalizedNumber(text, locale);

  String date(DateTime d) => DateFormat.yMd(locale).format(d.toLocal());
  String dateLong(DateTime d) => DateFormat.yMMMd(locale).format(d.toLocal());
  String time(DateTime d) => DateFormat.jm(locale).format(d.toLocal());
  String monthYear(DateTime d) => DateFormat.yMMMM(locale).format(d.toLocal());
  String monthYearShort(DateTime d) =>
      DateFormat.yMMM(locale).format(d.toLocal());
  String monthShort(DateTime d) => DateFormat.MMM(locale).format(d.toLocal());
  String weekday(DateTime d) => DateFormat.MMMEd(locale).format(d.toLocal());

  /// 1 = Montag.
  String weekdayName(int weekday) =>
      DateFormat.EEEE(locale).format(DateTime(2024, 1, weekday));

  String duration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    return h > 0 ? '$h h ${m.toString().padLeft(2, '0')} min' : '$m min';
  }
}

import 'dart:math' as math;

/// Erkannte Textzeile. Lage von 0 bis 1, Ursprung oben links.
class ScanLine {
  const ScanLine(
    this.text, {
    required this.x,
    required this.y,
    this.height = .02,
  });
  final String text;
  final double x;
  final double y;
  final double height;
}

/// Auf Belegen stehen Bezeichnung und Betrag weit auseinander und werden
/// einzeln erkannt. Hier kommen sie wieder in eine Zeile.
List<String> scanRows(List<ScanLine> lines) {
  final sorted = [...lines]
    ..sort((a, b) => (a.y + a.height / 2).compareTo(b.y + b.height / 2));
  final rows = <List<ScanLine>>[];
  for (final line in sorted) {
    final last = rows.lastOrNull?.last;
    final gap = last == null
        ? double.infinity
        : (line.y + line.height / 2) - (last.y + last.height / 2);
    if (last != null && gap < math.min(line.height, last.height) * .5) {
      rows.last.add(line);
    } else {
      rows.add([line]);
    }
  }
  return [
    for (final row in rows)
      (row..sort((a, b) => a.x.compareTo(b.x))).map((l) => l.text).join(' '),
  ];
}

class ReceiptScan {
  const ReceiptScan({this.amount, this.quantity, this.unit, this.date});

  /// In ganzen Währungseinheiten, z. B. 72.4.
  final double? amount;
  final double? quantity;

  /// `l`, `kg` oder `kWh`.
  final String? unit;
  final DateTime? date;

  bool get isEmpty => amount == null && quantity == null && date == null;
}

/// Liest Tank- und andere Kassenbelege. Was nicht eindeutig ist, bleibt leer:
/// Ein leeres Feld fällt auf, ein falscher Betrag nicht.
abstract final class ReceiptParser {
  static const _number =
      r'(?<![\d.,])\d{1,3}(?:[., ]\d{3})*[.,]\d{2,3}(?![\d.,]*\d)';
  static final _numbers = RegExp(_number);
  static final _total = RegExp(
    r'gesamt|summe|total|betrag|zu zahlen|zahlbetrag|importe|toplam|montant|'
    r'amount|tutar|da pagare|a pagar|à payer',
    caseSensitive: false,
  );
  static final _notTotal = RegExp(
    r'netto|net\b|mwst|ust\b|steuer|tax|vat|tva|iva\b|kdv|rückgeld|rueckgeld|'
    r'gegeben|change|rendu|resto|zwischen|subtotal|sous-total|rabatt|punkte|'
    r'ht\b|imponibile',
    caseSensitive: false,
  );
  static const _units =
      r'kwh|kg|liter|litres?|liters?|litri|litros?|litre|ltr|lt|l';
  static final _numberUnit = RegExp(
    '($_number)\\s*($_units)(?![a-z])',
    caseSensitive: false,
  );
  static final _unitNumber = RegExp(
    '(?<![/a-z])(?:(?:menge|volumen?|quantit\\w*|miktar\\w*|cantidad|energie)\\W*)?'
    '(kwh|kg|liter|litres?|liters?|litri|litros?|ltr)\\W{0,6}($_number)',
    caseSensitive: false,
  );
  static final _unitPrice = RegExp(r'(?<![\d.,])\d[.,]\d{3}(?!\d)');

  static ReceiptScan parse(
    List<ScanLine> lines, {
    required DateTime now,
    bool monthFirst = false,
  }) {
    final rows = [
      for (final r in scanRows(lines))
        // „72, 40“ und „72 ,40“ entstehen bei schwachem Druck.
        r.replaceAllMapped(
          RegExp(r'(\d) ?([.,]) ?(\d{2,3})(?!\d)'),
          (m) => '${m[1]}${m[2]}${m[3]}',
        ),
    ];
    final (quantity, unit) = _quantity(rows);
    return ReceiptScan(
      amount: _amount(rows, quantity),
      quantity: quantity,
      unit: unit,
      date: _date(rows, now, monthFirst),
    );
  }

  static double _value(String text) {
    final t = text.replaceAll(' ', '');
    final cut = math.max(t.lastIndexOf('.'), t.lastIndexOf(','));
    return double.parse(
      '${t.substring(0, cut).replaceAll(RegExp('[.,]'), '')}.'
      '${t.substring(cut + 1)}',
    );
  }

  static bool _isMoney(String t) => RegExp(r'[.,]\d{2}$').hasMatch(t);

  static (double?, String?) _quantity(List<String> rows) {
    for (final row in rows) {
      final a = _numberUnit.firstMatch(row);
      final b = a == null ? _unitNumber.firstMatch(row) : null;
      final number = a?[1] ?? b?[2];
      final unit = (a?[2] ?? b?[1])?.toLowerCase();
      if (number == null || unit == null) continue;
      final v = _value(number);
      if (v <= 0 || v > 2000) continue;
      return (
        v,
        unit == 'kwh'
            ? 'kWh'
            : unit == 'kg'
            ? 'kg'
            : 'l',
      );
    }
    return _quantityFromSum(rows);
  }

  /// Die Texterkennung liest „l“ oft als „1“. Dann verrät sich die Menge
  /// dadurch, dass sie mit dem Literpreis den Betrag ergibt.
  static (double?, String?) _quantityFromSum(List<String> rows) {
    final values = {
      for (final r in rows)
        for (final m in _numbers.allMatches(r)) m[0]!,
    };
    for (final p in values.where(_unitPrice.hasMatch)) {
      final price = _value(p);
      if (price < .2) continue;
      for (final q in values) {
        final quantity = _value(q);
        // Unter zwei Einheiten passt durch Rundung zu viel zufällig zusammen.
        if (q == p || quantity < 2) continue;
        for (final m in values.where(_isMoney)) {
          if (m == q || (_value(m) - quantity * price).abs() > .015) continue;
          final text = rows.join(' ').toLowerCase();
          return (
            quantity,
            text.contains('kwh')
                ? 'kWh'
                : text.contains('/kg')
                ? 'kg'
                : 'l',
          );
        }
      }
    }
    return (null, null);
  }

  static double? _amount(List<String> rows, double? quantity) {
    final money = <double>{
      for (final r in rows)
        for (final m in _numbers.allMatches(r))
          if (_isMoney(m[0]!)) _value(m[0]!),
    };
    // Sicherster Weg: Menge mal Literpreis steht als Betrag auf dem Beleg.
    if (quantity != null) {
      for (final r in rows) {
        for (final p in _unitPrice.allMatches(r)) {
          final price = _value(p[0]!);
          if (price == quantity) continue;
          for (final m in money) {
            if (m != quantity && (m - quantity * price).abs() <= .015) return m;
          }
        }
      }
    }
    final totals = <double>[];
    for (var i = 0; i < rows.length; i++) {
      if (!_total.hasMatch(rows[i]) || _notTotal.hasMatch(rows[i])) continue;
      // Steht der Betrag nicht daneben, dann oft in der Zeile darunter.
      for (final r in [rows[i], if (i + 1 < rows.length) rows[i + 1]]) {
        final found = [
          for (final m in _numbers.allMatches(r))
            if (_isMoney(m[0]!) && _value(m[0]!) != quantity) _value(m[0]!),
        ];
        if (found.isEmpty) continue;
        totals.add(found.last);
        break;
      }
    }
    return totals.isEmpty ? null : totals.reduce(math.max);
  }

  static DateTime? _date(List<String> rows, DateTime now, bool monthFirst) {
    DateTime? valid(int y, int m, int d) {
      final year = y < 100 ? 2000 + y : y;
      final date = DateTime(year, m, d, 12);
      final real = date.month == m && date.day == d;
      final today = DateTime(now.year, now.month, now.day, 23, 59);
      return real && !date.isAfter(today) && year >= now.year - 10
          ? date
          : null;
    }

    for (final row in rows) {
      for (final m in RegExp(
        r'(?<!\d)(\d{4})-(\d{2})-(\d{2})(?!\d)',
      ).allMatches(row)) {
        final d = valid(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
        if (d != null) return d;
      }
      for (final m in RegExp(
        r'(?<!\d)(\d{1,2})([./-])(\d{1,2})\2(\d{4}|\d{2})(?!\d)',
      ).allMatches(row)) {
        final a = int.parse(m[1]!);
        final b = int.parse(m[3]!);
        final y = int.parse(m[4]!);
        final d = monthFirst && m[2] == '/' ? valid(y, a, b) : valid(y, b, a);
        if (d != null) return d;
      }
    }
    return null;
  }
}

/// Sucht den Gesamtkilometerstand auf einem Foto des Tachos.
abstract final class OdometerParser {
  /// Werte in der Einheit des Tachos. [atLeast] ist die letzte Ablesung,
  /// [expected] der berechnete Stand.
  static int? parse(List<ScanLine> lines, {int? atLeast, int? expected}) {
    final found = <int>[
      for (final line in lines)
        for (final m in RegExp(
          // Keine Uhrzeiten und keine Tageskilometer mit Nachkommastelle.
          r'(?<![\d:.,])(\d{1,3}(?:[. ]\d{3})+|\d{3,7})(?![\d:]|[.,]\d)',
        ).allMatches(line.text))
          int.parse(m[1]!.replaceAll(RegExp(r'\D'), '')),
    ];
    if (expected == null) {
      // Der Gesamtstand ist die größte Zahl; Tempo und Drehzahl sind kleiner.
      final large = found.where((v) => v >= 1000 && v <= 2000000);
      return large.isEmpty ? null : large.reduce(math.max);
    }
    final plausible = found.where(
      (v) => v >= (atLeast ?? 0) && v <= expected + 20000 && v >= 100,
    );
    return plausible.isEmpty
        ? null
        : plausible.reduce(
            (a, b) => (a - expected).abs() <= (b - expected).abs() ? a : b,
          );
  }
}

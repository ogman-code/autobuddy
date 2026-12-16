import 'dart:typed_data';

/// Kategorien mit den Werten, die auch der Server verwendet.
enum DocumentCategory {
  invoice('invoice'),
  serviceBook('service_book'),
  inspection('inspection'),
  insurance('insurance'),
  registration('registration'),
  title('title'),
  purchase('purchase'),
  warranty('warranty'),
  other('other');

  const DocumentCategory(this.wire);
  final String wire;

  static DocumentCategory parse(String v) =>
      values.where((c) => c.wire == v).firstOrNull ?? other;

  /// Für die Verkaufsmappe vorausgewählt. Papiere, auf denen üblicherweise
  /// Anschrift, Vertragsdaten oder Preis stehen, wählt der Nutzer selbst.
  bool get suggestedForSale =>
      this == invoice ||
      this == serviceBook ||
      this == inspection ||
      this == warranty;
}

enum DocumentFormat {
  pdf('application/pdf', 'pdf'),
  jpeg('image/jpeg', 'jpg'),
  png('image/png', 'png');

  const DocumentFormat(this.mime, this.extension);
  final String mime;
  final String extension;

  static DocumentFormat? ofMime(String mime) =>
      values.where((f) => f.mime == mime).firstOrNull;

  /// Erkennt das Format am Inhalt. Dateiendungen sind nicht verlässlich.
  static DocumentFormat? detect(Uint8List head) {
    bool at(int offset, List<int> magic) {
      if (head.length < offset + magic.length) return false;
      for (var i = 0; i < magic.length; i++) {
        if (head[offset + i] != magic[i]) return false;
      }
      return true;
    }

    if (at(0, const [0xFF, 0xD8, 0xFF])) return jpeg;
    if (at(0, const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
      return png;
    }
    // Vor „%PDF-“ dürfen laut Praxis bis zu 1024 fremde Bytes stehen.
    for (var i = 0; i < head.length && i < 1024; i++) {
      if (at(i, const [0x25, 0x50, 0x44, 0x46, 0x2D])) return pdf;
    }
    return null;
  }
}

/// Grenze des vorbereiteten Server-Speichers.
const maxDocumentBytes = 20 * 1024 * 1024;

/// Nur selbst vergebene Dateinamen, siehe Wiederherstellung.
final documentFileName = RegExp(r'^[0-9a-f-]{36}\.(pdf|jpg|png)$');

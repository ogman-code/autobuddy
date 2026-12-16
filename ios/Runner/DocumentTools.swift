import PDFKit
import UIKit

/// Reine PDF-Werkzeuge der Fahrzeugakte, ohne Oberfläche und damit testbar.
enum DocumentTools {
  struct Failure: LocalizedError {
    let errorDescription: String?
  }

  /// A4-Breite in Punkt. Die Höhe folgt dem Seitenverhältnis des Scans.
  static let pageWidth: CGFloat = 595
  /// Etwa 240 dpi auf A4: gut lesbar, aber nur wenige hundert KB je Seite.
  static let maxPixels: CGFloat = 2000

  /// Schreibt gescannte Seiten in eine PDF-Datei. Holt jedes Bild einzeln, weil
  /// viele Seiten in voller Auflösung den Speicher sprengen.
  static func writePDF(pageCount: Int, to url: URL, page: (Int) -> UIImage) throws {
    let renderer = UIGraphicsPDFRenderer(
      bounds: CGRect(x: 0, y: 0, width: pageWidth, height: 842))
    try renderer.writePDF(to: url) { context in
      for index in 0..<pageCount {
        autoreleasepool {
          let image = compressed(page(index))
          let height = pageWidth * image.size.height / max(image.size.width, 1)
          let bounds = CGRect(x: 0, y: 0, width: pageWidth, height: height)
          context.beginPage(withBounds: bounds, pageInfo: [:])
          image.draw(in: bounds)
        }
      }
    }
  }

  private static func compressed(_ image: UIImage) -> UIImage {
    let pixels = max(image.size.width, image.size.height) * image.scale
    let factor = min(1, maxPixels / max(pixels, 1)) * image.scale
    let size = CGSize(width: image.size.width * factor, height: image.size.height * factor)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = true
    let data = UIGraphicsImageRenderer(size: size, format: format)
      .jpegData(withCompressionQuality: 0.7) { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
    return UIImage(data: data) ?? image
  }

  /// Hängt PDF-Dateien an `base` an und liefert die Pfade, die sich nicht
  /// einfügen ließen, etwa wegen eines Passworts.
  static func append(_ paths: [String], to base: String) throws -> [String] {
    let url = URL(fileURLWithPath: base)
    guard let target = PDFDocument(url: url) else {
      throw Failure(errorDescription: "Basisdatei nicht lesbar")
    }
    var skipped: [String] = []
    // Seiten verweisen auf ihr Dokument, das bis zum Schreiben leben muss.
    var sources: [PDFDocument] = []
    for path in paths {
      guard let source = PDFDocument(url: URL(fileURLWithPath: path)),
        !source.isLocked, source.allowsCopying, source.pageCount > 0
      else {
        skipped.append(path)
        continue
      }
      sources.append(source)
      for index in 0..<source.pageCount {
        guard let page = source.page(at: index)?.copy() as? PDFPage else { continue }
        target.insert(page, at: target.pageCount)
      }
    }
    if sources.isEmpty { return skipped }
    guard let data = target.dataRepresentation() else {
      throw Failure(errorDescription: "PDF nicht erzeugt")
    }
    try data.write(to: url, options: .atomic)
    return skipped
  }
}

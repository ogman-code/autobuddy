import Foundation
import Vision

/// Texterkennung auf dem Gerät. Das Bild verlässt das Handy nicht.
enum TextRecognizer {
  /// Zeilen mit Lage im Bild (0 bis 1, Ursprung oben links).
  static func recognize(url: URL) throws -> [[String: Any]] {
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    // Würde Zahlen und Abkürzungen auf Kassenbons „verbessern“.
    request.usesLanguageCorrection = false
    let supported = (try? request.supportedRecognitionLanguages()) ?? []
    let wanted = ["de-DE", "en-US", "fr-FR", "it-IT", "es-ES", "tr-TR"]
    request.recognitionLanguages = wanted.filter(supported.contains)
    // Beachtet die im Foto gespeicherte Drehung.
    try VNImageRequestHandler(url: url).perform([request])
    return (request.results ?? []).compactMap { line in
      guard let text = line.topCandidates(1).first?.string else { return nil }
      let box = line.boundingBox
      return [
        "text": text, "x": Double(box.minX), "y": Double(1 - box.maxY),
        "height": Double(box.height),
      ]
    }
  }
}

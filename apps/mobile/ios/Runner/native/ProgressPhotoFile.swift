import Flutter
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Schreibt Fortschrittsfotos (#1216). Sie liegen nur auf dem Gerät und in dessen Backup:
/// neu kodiert ohne Metadaten, nur bei entsperrtem iPhone lesbar, vollständig oder gar nicht.
/// Fehler nennen nie Datei oder Pfad.
enum ProgressPhotoFile {
  static let maximumDimension = 2048
  private static let quality = 0.85

  /// Läuft nicht auf dem Main Actor; Dekodieren und Kodieren dauern spürbar.
  static func write(_ data: Data, to path: String) async throws {
    let encoded = try encode(data)
    do {
      try encoded.write(to: URL(fileURLWithPath: path), options: [.atomic, .completeFileProtection])
    } catch let error as CocoaError where error.code == .fileWriteOutOfSpace {
      throw PigeonError(code: "storage_full", message: "Not enough storage for the photo.", details: nil)
    } catch let error as CocoaError where error.code == .fileWriteNoPermission {
      throw PigeonError(code: "device_locked", message: "Protected files are not writable.", details: nil)
    } catch {
      throw PigeonError(code: "photo_write_failed", message: "The photo could not be stored.", details: nil)
    }
  }

  /// Nur die Pixel gehen in die neue Datei, die Ausrichtung ist angewendet.
  static func encode(_ data: Data) throws -> Data {
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: maximumDimension,
    ]
    let output = NSMutableData()
    guard let source = CGImageSourceCreateWithData(data as CFData, nil),
      let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
      let destination = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil)
    else { throw unsupportedImage }
    CGImageDestinationAddImage(
      destination, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
    guard CGImageDestinationFinalize(destination) else { throw unsupportedImage }
    return output as Data
  }

  private static var unsupportedImage: PigeonError {
    PigeonError(code: "unsupported_image", message: "The photo could not be decoded.", details: nil)
  }
}

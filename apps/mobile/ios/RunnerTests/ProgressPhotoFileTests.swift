import ImageIO
import UIKit
import UniformTypeIdentifiers
import XCTest
@testable import Runner

/// Fortschrittsfotos (#1216): Größe, Metadaten und Schreibweg. Die Bilder sind einfarbige Flächen.
/// Die Schutzklasse wirkt nur auf einem echten Gerät und wird dort geprüft.
final class ProgressPhotoFileTests: XCTestCase {
  private var folder: URL!

  override func setUpWithError() throws {
    folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  }

  override func tearDownWithError() throws {
    try FileManager.default.removeItem(at: folder)
  }

  func testStoresSmallerUprightImageWithoutMetadata() async throws {
    let target = folder.appendingPathComponent("photo.jpg")

    try await ProgressPhotoFile.write(try Self.photo(width: 3000, height: 2000), to: target.path)

    let source = try XCTUnwrap(CGImageSourceCreateWithURL(target as CFURL, nil))
    let properties = try XCTUnwrap(
      CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
    // Um 90 Grad gedreht aufgenommen: Die Ausrichtung ist in die Pixel übernommen.
    XCTAssertEqual(properties[kCGImagePropertyPixelHeight] as? Int, ProgressPhotoFile.maximumDimension)
    XCTAssertEqual(try XCTUnwrap(properties[kCGImagePropertyPixelWidth] as? Int), 1365, accuracy: 1)
    XCTAssertEqual(properties[kCGImagePropertyOrientation] as? Int ?? 1, 1)
    XCTAssertNil(properties[kCGImagePropertyGPSDictionary])
    let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any] ?? [:]
    XCTAssertNil(exif[kCGImagePropertyExifDateTimeOriginal])
    let tiff = properties[kCGImagePropertyTIFFDictionary] as? [CFString: Any] ?? [:]
    XCTAssertNil(tiff[kCGImagePropertyTIFFMake])
    XCTAssertNil(tiff[kCGImagePropertyTIFFModel])
    XCTAssertNil(tiff[kCGImagePropertyTIFFDateTime])
    let values = try target.resourceValues(forKeys: [.isExcludedFromBackupKey])
    XCTAssertNotEqual(values.isExcludedFromBackup, true)
    XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), ["photo.jpg"])
  }

  func testUnreadableImageLeavesNoFile() async throws {
    await assertFailure("unsupported_image") {
      try await ProgressPhotoFile.write(
        Data("kein Bild".utf8), to: self.folder.appendingPathComponent("photo.jpg").path)
    }
    XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), [])
  }

  func testFailedWriteNamesNoPath() async throws {
    let photo = try Self.photo(width: 40, height: 20)
    await assertFailure("photo_write_failed") {
      try await ProgressPhotoFile.write(
        photo, to: self.folder.appendingPathComponent("fehlt/photo.jpg").path)
    }
  }

  private func assertFailure(_ code: String, _ action: () async throws -> Void) async {
    do {
      try await action()
      XCTFail("Expected \(code)")
    } catch let error as PigeonError {
      XCTAssertEqual(error.code, code)
      XCTAssertFalse((error.message ?? "").contains("/"))
    } catch {
      XCTFail("Unexpected error type")
    }
  }

  /// Graue Fläche mit Standort, Kamera, Aufnahmezeit und Ausrichtung „um 90 Grad gedreht“.
  private static func photo(width: Int, height: Int) throws -> Data {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    let size = CGSize(width: width, height: height)
    let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
      UIColor.gray.setFill()
      context.fill(CGRect(origin: .zero, size: size))
    }
    let output = NSMutableData()
    let destination = try XCTUnwrap(
      CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil))
    let properties: [CFString: Any] = [
      kCGImagePropertyOrientation: 6,
      kCGImagePropertyGPSDictionary: [
        kCGImagePropertyGPSLatitude: 1.0, kCGImagePropertyGPSLatitudeRef: "N",
        kCGImagePropertyGPSLongitude: 1.0, kCGImagePropertyGPSLongitudeRef: "E",
      ] as [CFString: Any],
      kCGImagePropertyExifDictionary: [
        kCGImagePropertyExifDateTimeOriginal: "2026:01:01 12:00:00"
      ] as [CFString: Any],
      kCGImagePropertyTIFFDictionary: [
        kCGImagePropertyTIFFMake: "Test", kCGImagePropertyTIFFModel: "Test",
      ] as [CFString: Any],
    ]
    CGImageDestinationAddImage(
      destination, try XCTUnwrap(image.cgImage), properties as CFDictionary)
    XCTAssertTrue(CGImageDestinationFinalize(destination))
    return output as Data
  }
}

/// Laden aus der Mediathek (#1216): Bricht der Nutzer ab und wählt neu, darf die späte Antwort des
/// alten Ladens nicht als neues Foto gelten.
@MainActor
final class PickedImageLoadTests: XCTestCase {
  private final class Answers {
    var values: [String] = []
  }

  func testCancelledLoadNeverAnswersForTheNextOne() async {
    let load = PickedImageLoad()
    let answers = Answers()
    let type = UTType.jpeg.identifier
    load.start(Self.provider("alt", after: 0.2), typeIdentifier: type) { data, _ in
      answers.values.append(String(decoding: data ?? Data(), as: UTF8.self))
    }
    XCTAssertTrue(load.cancel())

    let answered = expectation(description: "neues Foto")
    load.start(Self.provider("neu", after: 0.6), typeIdentifier: type) { data, _ in
      answers.values.append(String(decoding: data ?? Data(), as: UTF8.self))
      answered.fulfill()
    }
    await fulfillment(of: [answered], timeout: 20)

    XCTAssertEqual(answers.values, ["neu"])
    XCTAssertFalse(load.cancel(), "nach der Antwort läuft nichts mehr")
  }

  private static func provider(_ content: String, after delay: TimeInterval) -> NSItemProvider {
    let provider = NSItemProvider()
    provider.registerDataRepresentation(
      forTypeIdentifier: UTType.jpeg.identifier, visibility: .all
    ) { completion in
      DispatchQueue.global().asyncAfter(deadline: .now() + delay) {
        completion(Data(content.utf8), nil)
      }
      return nil
    }
    return provider
  }
}

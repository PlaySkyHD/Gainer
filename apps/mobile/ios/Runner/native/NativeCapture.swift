import AVFoundation
import Flutter
import ImageIO
import PhotosUI
import UIKit
import UniformTypeIdentifiers

@MainActor
final class NativeCapture: NSObject, PHPickerViewControllerDelegate, UIImagePickerControllerDelegate, UINavigationControllerDelegate, UIAdaptivePresentationControllerDelegate {
  private var imageContinuation: CheckedContinuation<PlatformCapturedImage?, Error>?
  private var captureInProgress = false
  private let imageLoad = PickedImageLoad()
  private var imagesContinuation: CheckedContinuation<PlatformPickedImages, Error>?
  private var imagesLoad: Task<Void, Never>?

  func scanBarcode() async throws -> String? {
    try beginCapture()
    try await ensureCameraPermission()
    let scanner = BarcodeScannerViewController()
    return try await withCheckedThrowingContinuation { continuation in
      scanner.onFinish = { [weak self] value in
        self?.captureInProgress = false
        continuation.resume(returning: value)
      }
      guard let presenter = Self.topViewController() else {
        captureInProgress = false
        continuation.resume(throwing: PigeonError(code: "capture_unavailable", message: "Camera presentation is unavailable.", details: nil))
        return
      }
      presenter.present(scanner, animated: true)
    }
  }

  func capturePhoto() async throws -> PlatformCapturedImage? {
    try beginCapture()
    try await ensureCameraPermission()
    guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
      captureInProgress = false
      throw PigeonError(code: "camera_unavailable", message: "A camera is not available on this device.", details: nil)
    }
    guard let presenter = Self.topViewController() else {
      captureInProgress = false
      throw PigeonError(code: "capture_unavailable", message: "Camera presentation is unavailable.", details: nil)
    }
    return try await withCheckedThrowingContinuation { continuation in
      let picker = UIImagePickerController()
      picker.sourceType = .camera
      picker.cameraCaptureMode = .photo
      picker.allowsEditing = false
      picker.delegate = self
      imageContinuation = continuation
      presenter.present(picker, animated: true)
    }
  }

  func chooseImage() async throws -> PlatformCapturedImage? {
    let presenter = try beginPicking()
    return try await withCheckedThrowingContinuation { continuation in
      imageContinuation = continuation
      presenter.present(makePicker(limit: 1), animated: true)
    }
  }

  /// Bis zu `limit` Bilder in der Reihenfolge der Auswahl. Ein nicht lesbares Bild zählt in
  /// `unreadableCount`, die übrigen bleiben.
  func chooseImages(limit: Int) async throws -> PlatformPickedImages {
    let presenter = try beginPicking()
    return try await withCheckedThrowingContinuation { continuation in
      imagesContinuation = continuation
      presenter.present(makePicker(limit: max(1, limit)), animated: true)
    }
  }

  private func beginPicking() throws -> UIViewController {
    try beginCapture()
    guard let presenter = Self.topViewController() else {
      captureInProgress = false
      throw PigeonError(code: "capture_unavailable", message: "Photo selection is unavailable.", details: nil)
    }
    return presenter
  }

  private func makePicker(limit: Int) -> PHPickerViewController {
    var configuration = PHPickerConfiguration(photoLibrary: .shared())
    configuration.filter = .images
    configuration.selectionLimit = limit
    configuration.selection = limit > 1 ? .ordered : .default
    configuration.preferredAssetRepresentationMode = .current
    let picker = PHPickerViewController(configuration: configuration)
    picker.delegate = self
    // Wegwischen meldet der Picker nicht. Es ist deshalb gesperrt („Abbrechen“ bleibt), und
    // presentationControllerDidDismiss fängt es ab, falls iOS es doch zulässt.
    picker.isModalInPresentation = true
    picker.presentationController?.delegate = self
    return picker
  }

  func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    picker.dismiss(animated: true)
    if imagesContinuation != nil {
      loadImages(results.map(\.itemProvider))
      return
    }
    guard let result = results.first else {
      finishImage(.success(nil))
      return
    }
    let provider = result.itemProvider
    let typeIdentifier = Self.imageType(of: provider)
    imageLoad.start(provider, typeIdentifier: typeIdentifier) { [weak self] data, error in
      if let error {
        self?.finishImage(.failure(error))
      } else if let data {
        self?.finishImage(Self.normalizedImage(data: data))
      } else {
        let mimeType = UTType(typeIdentifier)?.preferredMIMEType ?? "application/octet-stream"
        self?.finishImage(.failure(PigeonError(code: "unsupported_image", message: "The selected item is not a supported image (\(mimeType)).", details: nil)))
      }
    }
  }

  /// Nur nach einer Geste des Nutzers, nicht nach `dismiss`. Ohne Rückmeldung bliebe die Aufnahme
  /// als laufend markiert, und jeder weitere Versuch endete mit capture_in_progress.
  func presentationControllerDidDismiss(_: UIPresentationController) {
    finishImage(.success(nil))
    finishImages(PlatformPickedImages(images: [], unreadableCount: 0))
  }

  /// Lädt nacheinander, damit nie mehrere volle Bilder zugleich im Speicher liegen.
  private func loadImages(_ providers: [NSItemProvider]) {
    imagesLoad = Task { [weak self] in
      var images: [PlatformCapturedImage] = []
      for provider in providers {
        let data = await Self.loadImageData(provider)
        if Task.isCancelled { return }
        guard let data else { continue }
        let jpeg = await Task.detached {
          try? Self.jpeg(data: data, maximumBytes: 2 * 1024 * 1024, maximumDimension: 2048)
        }.value
        if Task.isCancelled { return }
        if let jpeg {
          images.append(PlatformCapturedImage(bytes: FlutterStandardTypedData(bytes: jpeg), mimeType: "image/jpeg"))
        }
      }
      self?.finishImages(PlatformPickedImages(images: images, unreadableCount: Int64(providers.count - images.count)))
    }
  }

  private static func loadImageData(_ provider: NSItemProvider) async -> Data? {
    await withCheckedContinuation { continuation in
      provider.loadDataRepresentation(forTypeIdentifier: imageType(of: provider)) { data, _ in
        continuation.resume(returning: data)
      }
    }
  }

  private static func imageType(of provider: NSItemProvider) -> String {
    provider.registeredTypeIdentifiers.first {
      UTType($0)?.conforms(to: .image) == true
    } ?? UTType.image.identifier
  }

  private func finishImages(_ picked: PlatformPickedImages) {
    guard let continuation = imagesContinuation else { return }
    imagesContinuation = nil
    imagesLoad = nil
    captureInProgress = false
    continuation.resume(returning: picked)
  }

  func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
    picker.dismiss(animated: true)
    finishImage(.success(nil))
  }

  func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
    picker.dismiss(animated: true)
    guard let image = info[.originalImage] as? UIImage else {
      finishImage(.failure(PigeonError(code: "capture_failed", message: "The captured photo could not be read.", details: nil)))
      return
    }
    guard let data = image.jpegData(compressionQuality: 0.95) else {
      finishImage(.failure(PigeonError(code: "capture_failed", message: "The captured photo could not be encoded.", details: nil)))
      return
    }
    finishImage(Self.normalizedImage(data: data))
  }

  private func finishImage(_ result: Result<PlatformCapturedImage?, Error>) {
    guard let continuation = imageContinuation else { return }
    imageContinuation = nil
    captureInProgress = false
    continuation.resume(with: result)
  }

  private func beginCapture() throws {
    // Die Mediathek ist schon zu, iOS lädt das Foto noch (etwa aus iCloud). Startet der Nutzer
    // neu, hat er darauf verzichtet: Der alte Aufruf endet als abgebrochen.
    if imageLoad.cancel() { finishImage(.success(nil)) }
    if let load = imagesLoad {
      load.cancel()
      finishImages(PlatformPickedImages(images: [], unreadableCount: 0))
    }
    guard !captureInProgress else {
      throw PigeonError(code: "capture_in_progress", message: "Another capture flow is already active.", details: nil)
    }
    captureInProgress = true
  }

  private func ensureCameraPermission() async throws {
    do {
      switch AVCaptureDevice.authorizationStatus(for: .video) {
      case .authorized:
        return
      case .notDetermined:
        guard await AVCaptureDevice.requestAccess(for: .video) else {
          throw PigeonError(code: "camera_permission_denied", message: "Camera access was denied. Manual entry remains available.", details: nil)
        }
      case .denied, .restricted:
        throw PigeonError(code: "camera_permission_denied", message: "Camera access is unavailable. Manual entry remains available.", details: nil)
      @unknown default:
        throw PigeonError(code: "camera_permission_unavailable", message: "Camera permission status is unknown.", details: nil)
      }
    } catch {
      captureInProgress = false
      throw error
    }
  }

  private static func normalizedImage(data: Data) -> Result<PlatformCapturedImage?, Error> {
    Result {
      let encoded = try jpeg(data: data, maximumBytes: 8 * 1024 * 1024, maximumDimension: 4096)
      return PlatformCapturedImage(bytes: FlutterStandardTypedData(bytes: encoded), mimeType: "image/jpeg")
    }
  }

  /// Neu kodiert, ohne Metadaten und in den Grenzen des Servers.
  private nonisolated static func jpeg(data: Data, maximumBytes: Int, maximumDimension: Int) throws -> Data {
    guard let source = CGImageSourceCreateWithData(data as CFData, nil),
      let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
      let sourceWidth = properties[kCGImagePropertyPixelWidth] as? Int,
      let sourceHeight = properties[kCGImagePropertyPixelHeight] as? Int,
      sourceWidth > 0,
      sourceHeight > 0
    else {
      throw PigeonError(code: "unsupported_image", message: "The selected image could not be decoded.", details: nil)
    }
    let sourcePixelCount = Double(sourceWidth) * Double(sourceHeight)
    let sourceLongestSide = Double(max(sourceWidth, sourceHeight))
    let dimensionForPixelLimit = sourcePixelCount > 16_000_000
      ? Int(sourceLongestSide * (sqrt(16_000_000 / sourcePixelCount)))
      : maximumDimension
    var dimension = min(maximumDimension, max(1, dimensionForPixelLimit))
    for _ in 0..<5 {
      let options: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceThumbnailMaxPixelSize: dimension,
        kCGImageSourceShouldCacheImmediately: false,
      ]
      guard let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
        throw PigeonError(code: "unsupported_image", message: "The selected image could not be decoded.", details: nil)
      }
      let normalized = UIImage(cgImage: thumbnail)
      for quality: CGFloat in [0.82, 0.76, 0.68] {
        if let encoded = normalized.jpegData(compressionQuality: quality), encoded.count <= maximumBytes {
          return encoded
        }
      }
      dimension = Int(Double(dimension) * 0.8)
    }
    throw PigeonError(code: "image_too_large", message: "The selected image could not be reduced enough.", details: nil)
  }

  private static func topViewController() -> UIViewController? {
    let scene = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .first { $0.activationState == .foregroundActive }
    var controller = scene?.windows.first(where: \.isKeyWindow)?.rootViewController
    while let presented = controller?.presentedViewController {
      controller = presented
    }
    return controller
  }
}

/// Lädt das gewählte Bild. Nach `cancel` oder einem neuen `start` kommt keine Antwort des alten
/// Ladens mehr an; sie beendete sonst die nächste Aufnahme mit dem falschen Foto.
@MainActor
final class PickedImageLoad {
  private var progress: Progress?
  private var generation = 0

  func start(
    _ provider: NSItemProvider, typeIdentifier: String,
    completion: @escaping @MainActor (Data?, Error?) -> Void
  ) {
    cancel()
    let current = generation
    progress = provider.loadDataRepresentation(forTypeIdentifier: typeIdentifier) { [weak self] data, error in
      Task { @MainActor in
        guard let self, self.generation == current else { return }
        self.progress = nil
        completion(data, error)
      }
    }
  }

  /// `true`, wenn noch ein Laden lief.
  @discardableResult
  func cancel() -> Bool {
    generation += 1
    defer { progress = nil }
    progress?.cancel()
    return progress != nil
  }
}

@MainActor
private final class BarcodeScannerViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
  var onFinish: ((String?) -> Void)?

  private let session = AVCaptureSession()
  private let sessionQueue = DispatchQueue(label: "com.gainer.mobile.capture-session")
  private var previewLayer: AVCaptureVideoPreviewLayer?
  private var hasFinished = false

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .black
    configureSession()
    NotificationCenter.default.addObserver(self, selector: #selector(applicationDidEnterBackground), name: UIApplication.didEnterBackgroundNotification, object: nil)
    NotificationCenter.default.addObserver(self, selector: #selector(applicationWillEnterForeground), name: UIApplication.willEnterForegroundNotification, object: nil)
    let cancel = UIButton(type: .system)
    cancel.setTitle("Abbrechen", for: .normal)
    cancel.setTitleColor(.white, for: .normal)
    cancel.titleLabel?.font = .preferredFont(forTextStyle: .headline)
    cancel.accessibilityLabel = "Barcode-Scan abbrechen"
    cancel.addTarget(self, action: #selector(cancelScan), for: .touchUpInside)
    cancel.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(cancel)
    NSLayoutConstraint.activate([
      cancel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      cancel.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -24),
      cancel.heightAnchor.constraint(greaterThanOrEqualToConstant: 48),
    ])
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    previewLayer?.frame = view.bounds
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    startScanning()
  }

  override func viewWillDisappear(_ animated: Bool) {
    super.viewWillDisappear(animated)
    stopScanning()
  }

  /// Wegwischen des Sheets ruft weder Abbrechen noch einen Treffer auf. Ohne
  /// Rückmeldung bliebe der Scan in NativeCapture als laufend markiert, und jeder
  /// weitere Versuch endete mit capture_in_progress.
  override func viewDidDisappear(_ animated: Bool) {
    super.viewDidDisappear(animated)
    guard isBeingDismissed, !hasFinished else { return }
    hasFinished = true
    onFinish?(nil)
    onFinish = nil
  }

  func startScanning() {
    sessionQueue.async { [session] in
      if !session.isRunning { session.startRunning() }
    }
  }

  private func stopScanning() {
    sessionQueue.async { [session] in
      if session.isRunning { session.stopRunning() }
    }
  }

  @objc private func applicationDidEnterBackground() { stopScanning() }

  @objc private func applicationWillEnterForeground() {
    guard viewIfLoaded?.window != nil else { return }
    startScanning()
  }

  private func configureSession() {
    guard let camera = AVCaptureDevice.default(for: .video),
      let input = try? AVCaptureDeviceInput(device: camera),
      session.canAddInput(input)
    else {
      finish(nil)
      return
    }
    session.addInput(input)
    let output = AVCaptureMetadataOutput()
    guard session.canAddOutput(output) else {
      finish(nil)
      return
    }
    session.addOutput(output)
    output.setMetadataObjectsDelegate(self, queue: .main)
    output.metadataObjectTypes = output.availableMetadataObjectTypes.filter {
      [.ean8, .ean13, .upce, .code39, .code93, .code128, .qr].contains($0)
    }
    let layer = AVCaptureVideoPreviewLayer(session: session)
    layer.videoGravity = .resizeAspectFill
    layer.frame = view.bounds
    previewLayer = layer
    view.layer.insertSublayer(layer, at: 0)
  }

  func metadataOutput(_: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from _: AVCaptureConnection) {
    guard let code = metadataObjects.compactMap({ $0 as? AVMetadataMachineReadableCodeObject }).first(where: { $0.stringValue != nil })?.stringValue else { return }
    finish(code)
  }

  @objc private func cancelScan() { finish(nil) }

  private func finish(_ value: String?) {
    guard !hasFinished else { return }
    hasFinished = true
    stopScanning()
    dismiss(animated: true) { [weak self] in
      self?.onFinish?(value)
      self?.onFinish = nil
    }
  }
}

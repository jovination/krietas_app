import AVFoundation
import AuthenticationServices
import Flutter
import QuickLook
import QuickLookThumbnailing
import Security
import UIKit
import UniformTypeIdentifiers
import WebKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let files = AttachmentPicker()
  private let passkeys = Passkeys()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "KrietasBrowser") else { return }
    files.register(registrar.messenger())
    registrar.register(WebPlayerFactory(registrar.messenger()), withId: "krietas/player")
    registrar.register(CameraFactory(registrar.messenger()), withId: "krietas/camera")
    FlutterMethodChannel(name: "krietas/browser", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { call, result in
        guard call.method == "open" else { result(FlutterMethodNotImplemented); return }
        guard let address = call.arguments as? String, let url = URL(string: address),
              let scheme = url.scheme, ["https", "http", "mailto"].contains(scheme),
              scheme == "mailto" || url.host?.isEmpty == false else { result(false); return }
        UIApplication.shared.open(url, options: [:]) { opened in result(opened) }
      }
    FlutterMethodChannel(name: "krietas/secrets", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { call, result in Secrets.handle(call, result) }
    FlutterMethodChannel(name: "krietas/passkeys", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { [passkeys] call, result in passkeys.handle(call, result) }
  }
}

/// Shows the phone's own passkey question. Options and answers are WebAuthn JSON.
private final class Passkeys: NSObject, ASAuthorizationControllerDelegate,
  ASAuthorizationControllerPresentationContextProviding
{
  private var answer: FlutterResult?
  private var controller: ASAuthorizationController?

  func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    guard ["use", "create"].contains(call.method) else { result(FlutterMethodNotImplemented); return }
    guard answer == nil, let text = call.arguments as? String,
          let options = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any],
          let challenge = Self.bytes(options["challenge"])
    else { result(FlutterError(code: "options", message: nil, details: nil)); return }

    let request: ASAuthorizationRequest
    if call.method == "use" {
      let site = options["rpId"] as? String ?? "krietas.com"
      let use = ASAuthorizationPlatformPublicKeyCredentialProvider(relyingPartyIdentifier: site)
        .createCredentialAssertionRequest(challenge: challenge)
      use.userVerificationPreference = .required
      use.allowedCredentials = (options["allowCredentials"] as? [[String: Any]] ?? [])
        .compactMap { Self.bytes($0["id"]) }
        .map { ASAuthorizationPlatformPublicKeyCredentialDescriptor(credentialID: $0) }
      request = use
    } else {
      let site = (options["rp"] as? [String: Any])?["id"] as? String ?? "krietas.com"
      guard let user = options["user"] as? [String: Any], let id = Self.bytes(user["id"]),
            let name = user["name"] as? String
      else { result(FlutterError(code: "options", message: nil, details: nil)); return }
      let create = ASAuthorizationPlatformPublicKeyCredentialProvider(relyingPartyIdentifier: site)
        .createCredentialRegistrationRequest(challenge: challenge, name: name, userID: id)
      create.userVerificationPreference = .required
      request = create
    }
    answer = result
    let shown = ASAuthorizationController(authorizationRequests: [request])
    shown.delegate = self
    shown.presentationContextProvider = self
    controller = shown
    shown.performRequests()
  }

  func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    return scenes.flatMap(\.windows).first(where: \.isKeyWindow) ?? ASPresentationAnchor()
  }

  func authorizationController(
    controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization
  ) {
    var id = Data(), response = [String: String]()
    switch authorization.credential {
    case let key as ASAuthorizationPlatformPublicKeyCredentialAssertion:
      id = key.credentialID
      response = [
        "clientDataJSON": Self.text(key.rawClientDataJSON),
        "authenticatorData": Self.text(key.rawAuthenticatorData),
        "signature": Self.text(key.signature),
        "userHandle": Self.text(key.userID),
      ]
    case let key as ASAuthorizationPlatformPublicKeyCredentialRegistration:
      guard let attestation = key.rawAttestationObject else {
        return finish(FlutterError(code: "credential", message: nil, details: nil))
      }
      id = key.credentialID
      response = [
        "clientDataJSON": Self.text(key.rawClientDataJSON),
        "attestationObject": Self.text(attestation),
      ]
    default:
      return finish(FlutterError(code: "credential", message: nil, details: nil))
    }
    let all: [String: Any] = [
      "id": Self.text(id), "rawId": Self.text(id), "type": "public-key",
      "authenticatorAttachment": "platform", "clientExtensionResults": [String: Any](),
      "response": response,
    ]
    let json = try? JSONSerialization.data(withJSONObject: all)
    finish(json.flatMap { String(data: $0, encoding: .utf8) })
  }

  func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
    if (error as? ASAuthorizationError)?.code == .canceled { return finish(nil) }
    finish(FlutterError(code: "passkey", message: nil, details: nil))
  }

  private func finish(_ value: Any?) {
    answer?(value)
    answer = nil
    controller = nil
  }

  /// Base64 for web addresses, as WebAuthn writes bytes.
  private static func bytes(_ value: Any?) -> Data? {
    guard var text = value as? String else { return nil }
    text = text.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
    text += String(repeating: "=", count: (4 - text.count % 4) % 4)
    return Data(base64Encoded: text)
  }

  private static func text(_ data: Data) -> String {
    data.base64EncodedString().replacingOccurrences(of: "+", with: "-")
      .replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
  }
}

/// Plays a post inside the app. Links in the player never lead out of it.
private final class WebPlayerFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(_ messenger: FlutterBinaryMessenger) { self.messenger = messenger }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol { FlutterStandardMessageCodec.sharedInstance() }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
    let page = args as? [String: String] ?? [:]
    let app = FlutterMethodChannel(name: "krietas/player/\(viewId)", binaryMessenger: messenger)
    return WebPlayer(frame, app, page["page"] ?? "", page["script"] ?? "")
  }
}

private final class WebPlayer: NSObject, FlutterPlatformView, WKNavigationDelegate {
  private static let home = URL(string: "https://krietas.com/")!
  private let web: WKWebView
  /// The page of a post, and not one made by the app.
  private let post: URL?
  private var title: NSKeyValueObservation?

  init(_ frame: CGRect, _ app: FlutterMethodChannel, _ page: String, _ script: String) {
    post = page.hasPrefix("https://") ? URL(string: page) : nil
    let settings = WKWebViewConfiguration()
    settings.allowsInlineMediaPlayback = true
    settings.mediaTypesRequiringUserActionForPlayback = []
    settings.websiteDataStore = .nonPersistent()
    if post != nil {
      settings.userContentController.addUserScript(
        WKUserScript(source: script, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
    }
    web = WKWebView(frame: frame, configuration: settings)
    super.init()
    web.isOpaque = false
    web.backgroundColor = .black
    web.scrollView.backgroundColor = .black
    web.scrollView.contentInsetAdjustmentBehavior = .never
    web.navigationDelegate = self
    // The page tells in its title how the video goes.
    title = web.observe(\.title) { view, _ in app.invokeMethod("title", arguments: view.title) }
    app.setMethodCallHandler { [weak web] call, result in
      guard let web else { result(nil); return }
      web.evaluateJavaScript(call.arguments as? String ?? "") { answer, _ in result(answer as? String) }
    }
    if let post { web.load(URLRequest(url: post)) } else { web.loadHTMLString(page, baseURL: Self.home) }
  }

  deinit { web.stopLoading() }

  func view() -> UIView { web }

  func webView(
    _ webView: WKWebView,
    decidePolicyFor action: WKNavigationAction,
    decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
  ) {
    let url = action.request.url
    let inside = action.targetFrame.map { !$0.isMainFrame } ?? false
    let web = ["https", "about", "blob", "data"].contains(url?.scheme ?? "")
    // The post itself may load again. Everything else on that page leads away.
    let same = action.targetFrame != nil && url?.host == post?.host && url?.lastPathComponent == post?.lastPathComponent
    let start = post == nil ? url == Self.home : same
    decisionHandler(start || inside && web ? .allow : .cancel)
  }
}

private final class CameraFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(_ messenger: FlutterBinaryMessenger) { self.messenger = messenger }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
    Camera(FlutterMethodChannel(name: "krietas/camera/\(viewId)", binaryMessenger: messenger))
  }
}

/// The back camera behind the scan frame. Nothing is written to storage.
private final class Camera: NSObject, FlutterPlatformView, AVCapturePhotoCaptureDelegate {
  private final class Screen: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    var picture: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
  }

  private let screen = Screen()
  private let session = AVCaptureSession()
  private let output = AVCapturePhotoOutput()
  private let queue = DispatchQueue(label: "com.krietas.camera")
  private let app: FlutterMethodChannel
  private var taking: (result: FlutterResult, part: CGRect)?

  init(_ app: FlutterMethodChannel) {
    self.app = app
    super.init()
    screen.backgroundColor = .black
    screen.picture.session = session
    screen.picture.videoGravity = .resizeAspectFill
    app.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { result(nil); return }
      switch call.method {
      case "start": result(nil); self.start()
      case "capture": self.capture(call.arguments as? [Double] ?? [], result)
      default: result(FlutterMethodNotImplemented)
      }
    }
  }

  deinit {
    let session = self.session
    queue.async { session.stopRunning() }
  }

  func view() -> UIView { screen }

  private func tell(_ what: String) {
    DispatchQueue.main.async { [weak self] in self?.app.invokeMethod(what, arguments: nil) }
  }

  private func start() {
    guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else {
      tell("missing"); return
    }
    AVCaptureDevice.requestAccess(for: .video) { [weak self] allowed in
      guard let self = self else { return }
      guard allowed else { self.tell("denied"); return }
      self.queue.async {
        self.session.beginConfiguration()
        self.session.sessionPreset = .photo
        guard let input = try? AVCaptureDeviceInput(device: camera), self.session.canAddInput(input),
              self.session.canAddOutput(self.output) else {
          self.session.commitConfiguration()
          self.tell("missing"); return
        }
        self.session.addInput(input)
        self.session.addOutput(self.output)
        self.session.commitConfiguration()
        self.session.startRunning()
        self.tell(self.session.isRunning ? "ready" : "missing")
      }
    }
  }

  private func capture(_ part: [Double], _ result: @escaping FlutterResult) {
    guard taking == nil, part.count == 4, session.isRunning else {
      result(FlutterError(code: "capture_failed", message: "The camera is not ready.", details: nil)); return
    }
    let size = screen.bounds.size
    let frame = CGRect(x: part[0] * size.width, y: part[1] * size.height,
      width: part[2] * size.width, height: part[3] * size.height)
    // Where the frame lies on the photo, which the sensor takes on its side.
    taking = (result, screen.picture.metadataOutputRectConverted(fromLayerRect: frame))
    output.capturePhoto(with: AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.jpeg]), delegate: self)
  }

  func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
    let bytes = error == nil ? photo.fileDataRepresentation() : nil
    DispatchQueue.main.async { [self] in
      guard let (result, part) = taking else { return }
      taking = nil
      queue.async {
        let card = bytes.flatMap { Self.cut($0, part) }
        DispatchQueue.main.async {
          result(card.map { FlutterStandardTypedData(bytes: $0) }
            ?? FlutterError(code: "capture_failed", message: "No image was captured.", details: nil))
        }
      }
    }
  }

  /// Keeps the part inside the frame and turns it upright.
  private static func cut(_ bytes: Data, _ part: CGRect) -> Data? {
    guard let photo = UIImage(data: bytes), let whole = photo.cgImage else { return nil }
    let w = CGFloat(whole.width), h = CGFloat(whole.height)
    let area = CGRect(x: part.minX * w, y: part.minY * h, width: part.width * w, height: part.height * h).integral
    guard let inside = whole.cropping(to: area) else { return nil }
    let card = UIImage(cgImage: inside, scale: 1, orientation: photo.imageOrientation)
    let shrink = min(1, 2000 / max(card.size.width, card.size.height))
    let size = CGSize(width: (card.size.width * shrink).rounded(), height: (card.size.height * shrink).rounded())
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = true
    return UIGraphicsImageRenderer(size: size, format: format)
      .jpegData(withCompressionQuality: 0.9) { _ in card.draw(in: CGRect(origin: .zero, size: size)) }
  }
}

/// The sign-in, kept in the Keychain of this phone only.
private enum Secrets {
  private static let item: [String: Any] = [
    kSecClass as String: kSecClassGenericPassword,
    kSecAttrService as String: "com.krietas.session",
    kSecAttrAccount as String: "tokens",
  ]

  static func handle(_ call: FlutterMethodCall, _ result: FlutterResult) {
    var status = errSecSuccess
    switch call.method {
    case "read":
      var found: CFTypeRef?
      status = SecItemCopyMatching(item.merging([kSecReturnData as String: true]) { $1 } as CFDictionary, &found)
      if status == errSecItemNotFound { result(nil); return }
      if status == errSecSuccess {
        result((found as? Data).flatMap { String(data: $0, encoding: .utf8) })
        return
      }
    case "write":
      SecItemDelete(item as CFDictionary)
      let value: [String: Any] = [
        kSecValueData as String: Data((call.arguments as? String ?? "").utf8),
        kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
      ]
      status = SecItemAdd(item.merging(value) { $1 } as CFDictionary, nil)
    case "delete":
      status = SecItemDelete(item as CFDictionary)
      if status == errSecItemNotFound { status = errSecSuccess }
    default:
      result(FlutterMethodNotImplemented)
      return
    }
    result(status == errSecSuccess ? nil : FlutterError(code: "secrets", message: "Keychain error \(status)", details: nil))
  }
}

/// The document picker grants access to the selected URL only. Keep the grant
/// while the sheet is open so a failed read can be retried from byte zero.
private final class AttachmentPicker: NSObject, UIDocumentPickerDelegate {
  private let queue = DispatchQueue(label: "com.krietas.file-reader")
  private var pending: FlutterResult?
  private var exporter: FileExporter?
  private var viewer: FileViewer?
  private var sources: [String: (url: URL, scoped: Bool)] = [:]
  private var streams: [String: FileHandle] = [:]

  func register(_ messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "krietas/files", binaryMessenger: messenger)
      .setMethodCallHandler { [self] call, result in
        if call.method == "pick" { pick(call.arguments as? String, result); return }
        if call.method == "export" || call.method == "share" { send(call, result); return }
        if call.method == "picture" { picture(call.arguments as? String, result); return }
        if call.method == "frame" { frame(call.arguments as? String, result); return }
        if call.method == "view" { view(call.arguments as? String, result); return }
        queue.async {
          do {
            let id = call.arguments as? String ?? ""
            let value: Any?
            switch call.method {
            case "directory":
              var folder = try FileManager.default.url(for: .applicationSupportDirectory,
                in: .userDomainMask, appropriateFor: nil, create: true).appendingPathComponent("attachments")
              try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                attributes: [.protectionKey: FileProtectionType.complete])
              var props = URLResourceValues()
              props.isExcludedFromBackup = true
              try folder.setResourceValues(props)
              value = folder.path
            case "begin":
              guard let source = self.sources[id] else { throw CocoaError(.fileNoSuchFile) }
              try self.streams.removeValue(forKey: id)?.close()
              self.streams[id] = try FileHandle(forReadingFrom: source.url)
              value = nil
            case "read":
              guard let stream = self.streams[id] else { throw CocoaError(.fileReadUnknown) }
              value = try stream.read(upToCount: 256 * 1024).map { FlutterStandardTypedData(bytes: $0) }
            case "close", "release":
              try self.streams.removeValue(forKey: id)?.close()
              if call.method == "release", let source = self.sources.removeValue(forKey: id) {
                if source.scoped { source.url.stopAccessingSecurityScopedResource() }
              }
              value = nil
            default: value = FlutterMethodNotImplemented
            }
            DispatchQueue.main.async { result(value) }
          } catch {
            DispatchQueue.main.async { result(FlutterError(code: "file_unavailable", message: "Unable to read the selected file.", details: nil)) }
          }
        }
      }
  }

  /// Only files this app imported may be shown.
  private func owned(_ path: String?) -> URL? {
    guard let path = path, let support = try? FileManager.default.url(for: .applicationSupportDirectory,
      in: .userDomainMask, appropriateFor: nil, create: false) else { return nil }
    let root = support.appendingPathComponent("attachments").resolvingSymlinksInPath().path + "/"
    let file = URL(fileURLWithPath: path).resolvingSymlinksInPath()
    guard file.path.hasPrefix(root), FileManager.default.isReadableFile(atPath: file.path) else { return nil }
    return file
  }

  /// First video frame or first page, small enough for a preview.
  private func picture(_ path: String?, _ result: @escaping FlutterResult) {
    guard let file = owned(path) else { result(nil); return }
    let request = QLThumbnailGenerator.Request(fileAt: file, size: CGSize(width: 540, height: 540),
      scale: 2, representationTypes: .thumbnail)
    QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { image, _ in
      let bytes = image?.uiImage.jpegData(compressionQuality: 0.85)
      DispatchQueue.main.async { result(bytes.map { FlutterStandardTypedData(bytes: $0) }) }
    }
  }

  /// A still of a public video of ours. Only the part that holds it is loaded.
  private func frame(_ address: String?, _ result: @escaping FlutterResult) {
    guard let address = address, let url = URL(string: address), url.scheme == "https",
          url.host?.hasSuffix(".t3.tigrisfiles.io") == true else { result(nil); return }
    let maker = AVAssetImageGenerator(asset: AVURLAsset(url: url))
    maker.appliesPreferredTrackTransform = true
    maker.maximumSize = CGSize(width: 640, height: 1138)
    let time = NSValue(time: CMTime(seconds: 1, preferredTimescale: 600))
    maker.generateCGImagesAsynchronously(forTimes: [time]) { _, image, _, _, _ in
      let bytes = image.flatMap { UIImage(cgImage: $0).jpegData(compressionQuality: 0.8) }
      DispatchQueue.main.async {
        _ = maker  // Stays until its picture is there.
        result(bytes.map { FlutterStandardTypedData(bytes: $0) })
      }
    }
  }

  private func view(_ path: String?, _ result: @escaping FlutterResult) {
    guard viewer == nil, let file = owned(path), QLPreviewController.canPreview(file as NSURL),
          let presenter = topController() else { result(false); return }
    let shown = FileViewer(file) { [weak self] in self?.viewer = nil }
    viewer = shown
    let controller = QLPreviewController()
    controller.dataSource = shown
    controller.delegate = shown
    presenter.present(controller, animated: !UIAccessibility.isReduceMotionEnabled) { result(true) }
  }

  private func topController() -> UIViewController? {
    var top = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }.first { $0.isKeyWindow }?.rootViewController
    while let modal = top?.presentedViewController { top = modal }
    return top
  }

  private func send(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    guard exporter == nil else {
      result(FlutterError(code: "busy", message: "Another file is being saved.", details: nil)); return
    }
    guard let args = call.arguments as? [String: Any], let name = args["name"] as? String,
          let bytes = (args["bytes"] as? FlutterStandardTypedData)?.data, let presenter = topController() else {
      result(FlutterError(code: "export_unavailable", message: "Unable to save the file.", details: nil)); return
    }
    exporter = FileExporter { [weak self] value in self?.exporter = nil; result(value) }
    exporter?.start(name, bytes, share: call.method == "share", from: presenter)
  }

  private func pick(_ use: String?, _ result: @escaping FlutterResult) {
    guard pending == nil else {
      result(FlutterError(code: "busy", message: "Another picker is open.", details: nil)); return
    }
    guard let presenter = topController() else {
      result(FlutterError(code: "picker_unavailable", message: "No active window.", details: nil)); return
    }
    let types: [UTType]
    switch use {
    case "image": types = [.image]
    case "media": types = [.image, .movie]
    case "document": types = [.jpeg, .png, .pdf] + ["doc", "docx"].compactMap { UTType(filenameExtension: $0) }
    case "deliverable": types = [.image, .movie, .pdf]
    default: types = [.item]
    }
    pending = result
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: false)
    picker.delegate = self
    picker.modalPresentationStyle = .fullScreen
    presenter.present(picker, animated: !UIAccessibility.isReduceMotionEnabled)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    pending?(nil)
    pending = nil
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    guard let result = pending else { return }
    pending = nil
    guard let url = urls.first else { result(nil); return }
    queue.async {
      let id = UUID().uuidString
      let scoped = url.startAccessingSecurityScopedResource()
      self.sources[id] = (url, scoped)
      let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize
      var value: [String: Any] = ["id": id, "name": url.lastPathComponent]
      if let size = size { value["size"] = size }
      DispatchQueue.main.async { result(value) }
    }
  }
}

/// Writes a private temporary copy, lets the person choose where it goes, then
/// removes the copy again.
private final class FileExporter: NSObject, UIDocumentPickerDelegate {
  private let done: (Any?) -> Void
  private var folder: URL?

  init(_ done: @escaping (Any?) -> Void) { self.done = done }

  func start(_ name: String, _ bytes: Data, share: Bool, from presenter: UIViewController) {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("krietas-export-" + UUID().uuidString)
    self.folder = folder
    let file = folder.appendingPathComponent(name)
    do {
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      try bytes.write(to: file, options: [.atomic, .completeFileProtection])
    } catch {
      finish(FlutterError(code: "export_failed", message: "Unable to save the file.", details: nil)); return
    }
    let animated = !UIAccessibility.isReduceMotionEnabled
    if share {
      let sheet = UIActivityViewController(activityItems: [file], applicationActivities: nil)
      sheet.popoverPresentationController?.sourceView = presenter.view
      sheet.popoverPresentationController?.sourceRect = CGRect(x: presenter.view.bounds.midX, y: presenter.view.bounds.maxY, width: 0, height: 0)
      sheet.completionWithItemsHandler = { _, _, _, _ in self.finish(true) }
      presenter.present(sheet, animated: animated)
    } else {
      let picker = UIDocumentPickerViewController(forExporting: [file], asCopy: true)
      picker.delegate = self
      presenter.present(picker, animated: animated)
    }
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) { finish(!urls.isEmpty) }
  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { finish(false) }

  private func finish(_ value: Any?) {
    if let folder = folder { try? FileManager.default.removeItem(at: folder) }
    folder = nil
    done(value)
  }
}

/// Keeps one private file open in the system viewer.
private final class FileViewer: NSObject, QLPreviewControllerDataSource, QLPreviewControllerDelegate {
  private let file: URL
  private let done: () -> Void

  init(_ file: URL, _ done: @escaping () -> Void) { self.file = file; self.done = done }

  func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }
  func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem { file as NSURL }
  func previewControllerDidDismiss(_ controller: QLPreviewController) { done() }
}

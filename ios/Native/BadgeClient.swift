import Combine
import Foundation
import ImageIO
import UIKit

public struct BadgeError: LocalizedError {
  public let code: String
  public let message: String
  public var errorDescription: String? { message }
  public init(_ code: String, _ message: String) {
    self.code = code
    self.message = message
  }
}

public enum BadgePhoto {
  public static let maxBytes = 32 * 1024 * 1024

  /// Normalize orientation, center crop and discard source metadata. Run off the main thread.
  public static func prepare(_ data: Data) throws -> Data {
    let invalid = BadgeError("INVALID_PHOTO", "Choose a local JPEG or PNG up to 32 MiB.")
    guard (1...maxBytes).contains(data.count),
      let source = CGImageSourceCreateWithData(data as CFData, nil),
      let type = CGImageSourceGetType(source) as String?,
      ["public.jpeg", "public.png"].contains(type), CGImageSourceGetCount(source) == 1,
      let meta = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
      let width = meta[kCGImagePropertyPixelWidth] as? Int,
      let height = meta[kCGImagePropertyPixelHeight] as? Int,
      (1...16384).contains(width), (1...16384).contains(height),
      width * height <= 64_000_000
    else { throw invalid }
    let limit = min(max(width, height), max(720, 720 * max(width, height) / min(width, height)))
    let opts: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: limit,
    ]
    guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, opts as CFDictionary) else {
      throw invalid
    }
    let edge = min(image.width, image.height)
    guard
      let square = image.cropping(
        to: CGRect(
          x: (image.width - edge) / 2, y: (image.height - edge) / 2,
          width: edge, height: edge))
    else { throw invalid }
    let bounds = CGRect(x: 0, y: 0, width: 360, height: 360)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = true
    format.preferredRange = .standard
    let output = UIGraphicsImageRenderer(bounds: bounds, format: format).image { ctx in
      UIColor.black.setFill()
      ctx.fill(bounds)
      ctx.cgContext.interpolationQuality = .high
      UIImage(cgImage: square).draw(in: bounds)
    }
    for quality: CGFloat in [0.88, 0.76, 0.64] {
      if let jpeg = output.jpegData(compressionQuality: quality), HMBTransport.validPhoto(jpeg) {
        return jpeg
      }
    }
    throw BadgeError("FORMAT", "This JPEG encoder cannot produce the required 360 × 360 format.")
  }
}

@MainActor
public final class BadgeClient: ObservableObject {
  public static let shared = BadgeClient()
  public enum State: String { case idle, connecting, ready, writing }
  @Published public private(set) var state: State = .idle
  @Published public private(set) var progress: Double = 0
  @Published public private(set) var name: String = "Hypemuse"

  private var driver: HMBTransport?
  private var expected = ""
  private var target = ""
  private var deadline: DispatchWorkItem?
  private var pending: ((Result<Void, BadgeError>) -> Void)?
  private var operation = UUID()
  private init() {}

  nonisolated public static func address(_ input: String) -> String? {
    guard input.count <= 1024 else { return nil }
    var raw = input.trimmingCharacters(in: .whitespacesAndNewlines)
    if raw.contains("://") {
      guard let url = URLComponents(string: raw), url.scheme == "https",
        url.host?.lowercased() == "hype-muse.com", url.user == nil, url.password == nil,
        (url.port ?? 443) == 443, url.fragment == nil,
        ["/download", "/download/"].contains(url.percentEncodedPath)
      else { return nil }
      let query = url.queryItems ?? []
      let actions = query.filter { $0.name == "action" }
      let addresses = query.filter { $0.name == "mac" }
      guard actions.count == 1, actions.first?.value == "connect-device", addresses.count == 1,
        let value = addresses.first?.value
      else { return nil }
      raw = value
    }
    let hex = raw.filter { !$0.isWhitespace && $0 != "-" && $0 != ":" }.uppercased()
    guard hex.count == 12, hex.allSatisfy({ $0.isASCII && $0.isHexDigit }) else { return nil }
    let chars = Array(hex)
    return stride(from: 0, to: 12, by: 2).map { String(chars[$0...($0 + 1)]) }.joined(
      separator: ":")
  }

  nonisolated public static func product(partner: String? = nil) throws -> URL {
    var url = URLComponents(string: "https://hype-muse.com/product/pixel-badge/")!
    if let partner = partner {
      guard (1...48).contains(partner.count),
        partner.allSatisfy({
          $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_")
        })
      else { throw BadgeError("PARTNER", "Use a public partner code.") }
      url.queryItems = [
        URLQueryItem(name: "utm_source", value: partner),
        URLQueryItem(name: "utm_medium", value: "app"),
        URLQueryItem(name: "utm_campaign", value: "badge_sdk"),
      ]
    }
    return url.url!
  }

  public func connect(_ input: String) async throws {
    guard state == .idle else { throw BadgeError("BUSY", "Disconnect the current session first.") }
    guard let mac = Self.address(input) else {
      throw BadgeError("BAD_TARGET", "Invalid badge address.")
    }
    guard Bundle.main.object(forInfoDictionaryKey: "NSBluetoothAlwaysUsageDescription") != nil
    else { throw BadgeError("PERMISSION", "Host must provide a Bluetooth usage description.") }
    let transport = HMBTransport()
    driver = transport
    expected = mac
    transport.event = { [weak self, weak transport] event, value in
      guard let self = self, let transport = transport, self.driver === transport else { return }
      self.handle(event, value)
    }
    try await perform(.connecting, seconds: 45) { token in
      transport.start(mac) { [weak self] result in
        DispatchQueue.main.async {
          guard let self = self, self.operation == token else { return }
          if let error = result as? NSError {
            self.fail(self.convert(error))
          } else if (result as? NSNumber)?.boolValue != true {
            self.fail(BadgeError("REJECTED", "Could not start pairing."))
          }
        }
      }
    }
  }

  /// Sends a JPEG, PNG, GIF or local video and returns only after a write acknowledgement.
  public func send(_ data: Data) async throws {
    try await write(data, prepared: false)
  }

  // The gallery has already normalized and previewed this JPEG.
  func sendPrepared(_ jpeg: Data) async throws {
    try await write(jpeg, prepared: true)
  }

  private func write(_ data: Data, prepared: Bool) async throws {
    guard state == .ready, driver != nil else {
      throw BadgeError("NOT_READY", "Connect a badge first.")
    }
    let motion = !prepared && HMBMedia.isMotion(data)
    try await perform(.writing, seconds: motion ? 900 : 120) { token in
      DispatchQueue.global(qos: .userInitiated).async { [weak self] in
        let encoded = Result { (prepared || motion) ? data : try BadgePhoto.prepare(data) }
        DispatchQueue.main.async { [weak self] in
          guard let self = self, self.operation == token, let transport = self.driver else {
            return
          }
          guard case .success(let bytes) = encoded else {
            self.finish(.failure(BadgeError("INVALID_PHOTO", "Choose a local JPEG or PNG.")))
            return
          }
          let reply: HMBReply = { [weak self] result in
            DispatchQueue.main.async {
              guard let self = self, self.operation == token else { return }
              if let error = result as? NSError {
                self.fail(self.convert(error))
              } else if (result as? NSNumber)?.boolValue == true {
                self.finish(.success(()))
              } else {
                self.fail(BadgeError("UNCONFIRMED", "Check your badge before retrying."))
              }
            }
          }
          if motion { transport.writeMotion(bytes, address: self.target, reply: reply) }
          else { transport.write(bytes, address: self.target, reply: reply) }
        }
      }
    }
  }

  public func disconnect() {
    if state != .idle { fail(BadgeError("DISCONNECTED", "Badge disconnected.")) }
  }

  private func handle(_ event: String, _ value: Any) {
    if event == "onUploadProgress", state == .writing, let p = value as? NSNumber {
      progress = min(0.99, max(0, p.doubleValue))
      return
    }
    guard event == "onConnectionStateChanged", let data = value as? [String: Any] else { return }
    switch data["status"] as? Int {
    case 0: fail(BadgeError("DISCONNECTED", "Check Bluetooth and the selected badge."))
    case 2:
      guard let request = data["requested"] as? String, Self.address(request) == expected,
        let id = data["address"] as? String, !id.isEmpty, target.isEmpty || id == target
      else {
        fail(BadgeError("BAD_TARGET", "The badge does not match."))
        return
      }
      guard state == .connecting else { return }
      target = id
      if let label = data["name"] as? String, !label.isEmpty, label != "Unknown" { name = label }
      finish(.success(()))
    default: break
    }
  }

  private func perform(_ next: State, seconds: Double, start: (UUID) -> Void) async throws {
    let token = UUID()
    operation = token
    try await withTaskCancellationHandler(
      operation: {
        try await withCheckedThrowingContinuation {
          (continuation: CheckedContinuation<Void, Error>) in
          pending = { continuation.resume(with: $0.mapError { $0 as Error }) }
          let timeout = DispatchWorkItem { [weak self] in
            guard self?.operation == token else { return }
            self?.fail(BadgeError("TIMEOUT", "No confirmation. Check the badge before retrying."))
          }
          deadline = timeout
          DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: timeout)
          progress = 0
          state = next
          if Task.isCancelled { disconnect() } else { start(token) }
        }
      },
      onCancel: {
        Task { @MainActor in if self.operation == token { self.disconnect() } }
      })
  }

  private func finish(_ result: Result<Void, BadgeError>) {
    operation = UUID()
    deadline?.cancel()
    deadline = nil
    let callback = pending
    pending = nil
    state = driver == nil ? .idle : .ready
    progress = 0
    callback?(result)
  }

  private func fail(_ error: BadgeError) {
    let old = driver
    driver = nil
    old?.event = nil
    operation = UUID()
    old?.disconnect { _ in }
    expected = ""
    target = ""
    name = "Hypemuse"
    finish(.failure(error))
  }

  private func convert(_ error: NSError) -> BadgeError {
    BadgeError(error.userInfo["badgeCode"] as? String ?? "BLUETOOTH", error.localizedDescription)
  }
}

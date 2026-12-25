import Foundation
import HypeMuse
import UIKit

// The selectors below match HypeMuseBadge.m. Bridge arguments never carry a URL or remote asset.
@objc(HypeMuseBadge) public final class HypeMuseBadge: NSObject {
  public typealias Resolve = (Any?) -> Void
  public typealias Reject = (String, String, NSError?) -> Void
  @MainActor private weak var page: UIViewController?
  @MainActor private var ownsSession = false
  @MainActor private var invalidated = false

  @objc public static func requiresMainQueueSetup() -> Bool { false }

  private static func decode(_ input: String) throws -> Data {
    guard !input.isEmpty, input.utf8.count <= 44_739_244,
      let data = Data(base64Encoded: input), data.count <= BadgePhoto.maxBytes
    else { throw BadgeError("INVALID_PHOTO", "Invalid Base64 or photo larger than 32 MiB.") }
    return data
  }

  private func run(_ resolve: @escaping Resolve, _ reject: @escaping Reject,
                   _ work: @MainActor @escaping (BadgeClient) async throws -> Any?) {
    Task { @MainActor in
      do {
        guard !invalidated else { throw BadgeError("CLOSED", "Module closed.") }
        let result = try await work(BadgeClient.shared)
        resolve(result)
      } catch let error as BadgeError {
        reject(error.code, error.message, nil)
      } catch {
        reject("UNAVAILABLE", "Unable to complete this operation.", nil)
      }
    }
  }

  @objc(open:partner:resolve:reject:)
  public func open(_ photo: String?, partner: String?, resolve: @escaping Resolve, reject: @escaping Reject) {
    let decoded = Result { try photo.map(Self.decode) }
    run(resolve, reject) { [self] client in
      let image = try decoded.get()
      _ = try BadgeClient.product(partner: partner)
      guard client.state == .idle, page == nil else {
        throw BadgeError("BUSY", "Close the current Device session first.")
      }
      let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        .filter { $0.activationState == .foregroundActive }
        .flatMap { $0.windows }.filter { $0.isKeyWindow }
      guard windows.count == 1, var presenter = windows.first?.rootViewController else {
        throw BadgeError("NO_SCREEN", "Open from one foreground window.")
      }
      while let next = presenter.presentedViewController { presenter = next }
      guard presenter.viewIfLoaded?.window != nil, !presenter.isBeingDismissed,
            !presenter.isBeingPresented, !(presenter is UIAlertController) else {
        throw BadgeError("BUSY", "Wait for the current transition to finish.")
      }
      let controller = BadgeDeviceView.controller(image: image, partner: partner)
      controller.modalPresentationStyle = .fullScreen
      page = controller
      ownsSession = false
      presenter.present(controller, animated: true)
      return nil
    }
  }

  @objc(connect:resolve:reject:)
  public func connect(_ address: String, resolve: @escaping Resolve, reject: @escaping Reject) {
    run(resolve, reject) { [self] client in
      guard client.state == .idle, page == nil else {
        throw BadgeError("BUSY", "Close the current Device session first.")
      }
      ownsSession = true
      do { try await client.connect(address) }
      catch { ownsSession = false; throw error }
      return nil
    }
  }

  @objc(send:resolve:reject:)
  public func send(_ photo: String, resolve: @escaping Resolve, reject: @escaping Reject) {
    let decoded = Result { try Self.decode(photo) }
    run(resolve, reject) { [self] client in
      guard ownsSession, page == nil else {
        throw BadgeError("NOT_READY", "Connect in headless mode first.")
      }
      try await client.send(decoded.get())
      return nil
    }
  }

  @objc(getState:reject:)
  public func getState(_ resolve: @escaping Resolve, reject: @escaping Reject) {
    run(resolve, reject) { client in client.state.rawValue }
  }

  @MainActor private func closeSession() {
    if ownsSession && page == nil { BadgeClient.shared.disconnect() }
    ownsSession = false
  }

  @objc(disconnect:reject:)
  public func disconnect(_ resolve: @escaping Resolve, reject: @escaping Reject) {
    run(resolve, reject) { [self] _ in closeSession(); return nil }
  }

  @objc public func invalidate() {
    Task { @MainActor in
      invalidated = true
      closeSession()
    }
  }
}

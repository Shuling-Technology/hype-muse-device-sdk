import AVFoundation
import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

private struct Piece: Identifiable {
  let id = UUID()
  let bytes: Data
  let preview: UIImage
  let motion: Bool
}

private enum Panel: String, Identifiable {
  case pick, pair
  var id: String { rawValue }
}

@MainActor public struct BadgeDeviceView: View {
  @Environment(\.locale) private var locale
  private func tr(_ key: String) -> String { BadgeText.lookup(key, locale: locale) }
  @ObservedObject private var client = BadgeClient.shared
  @Environment(\.dismiss) private var dismiss
  @Environment(\.openURL) private var openURL
  @State private var items = [Piece]()
  @State private var saved: Piece?
  @State private var selected: Piece?
  @State private var panel: Panel?
  @State private var expanded = false
  @State private var error: String?
  @State private var started = false
  @State private var ownsSession = false
  @State private var pendingCode: String?
  @State private var transfer: Task<Void, Never>?
  private let image: Data?
  private let partner: String?
  private let showClose: Bool
  private let mint = Color(red: 0.39, green: 0.92, blue: 0.76)
  private let pink = Color(red: 0.90, green: 0.44, blue: 0.97)
  private var ready: Bool { client.state == .ready || client.state == .writing }
  private var busy: Bool { client.state == .writing || client.state == .connecting }

  public init(image: Data? = nil, partner: String? = nil, showClose: Bool = false) {
    self.image = image
    self.partner = partner
    self.showClose = showClose
  }

  /// Present this controller modally from UIKit.
  public static func controller(image: Data? = nil, partner: String? = nil) -> UIViewController {
    UIHostingController(rootView: BadgeDeviceView(image: image, partner: partner, showClose: true))
  }

  private static let rim: UIImage = {
    let owner = Bundle(for: HMBTransport.self)
    for container in [owner, Bundle.main] {
      if let path = container.url(forResource: "HypeMuseBadge", withExtension: "bundle"),
        let bundle = Bundle(url: path),
        let image = UIImage(named: "device_badge.jpg", in: bundle, compatibleWith: nil)
      {
        return image
      }
    }
    return UIImage()
  }()

  public var body: some View {
    GeometryReader { proxy in
      ZStack {
        RadialGradient(
          colors: [
            Color(red: 0.155, green: 0.135, blue: 0.28), Color(red: 0.10, green: 0.11, blue: 0.20),
            Color(red: 0.035, green: 0.055, blue: 0.07),
          ], center: .topLeading, startRadius: 0,
          endRadius: proxy.size.width * 1.2
        ).ignoresSafeArea()
        VStack(spacing: 0) {
          header
          ScrollView {
            VStack(spacing: 18) {
              if !expanded {
                face(min(proxy.size.width * 0.605, proxy.size.height < 680 ? 184 : 236))
              }
              gallery
            }.padding(.top, 18)
          }
          action.padding(.horizontal, 20).padding(.vertical, 12)
        }.frame(maxWidth: 560)
      }
    }
    .foregroundColor(.white)
    .preferredColorScheme(.dark)
    .sheet(item: $panel, onDismiss: afterPanel) { which in
      switch which {
      case .pick:
        PhotoPicker { value in
          panel = nil
          if let value = value { add(value) }
        }
      case .pair:
        PairView(sending: selected != nil) { code in
          pendingCode = code
          panel = nil
        }
      }
    }
    .onAppear {
      guard !started else { return }
      started = true
      if let image = image { add(image) }
    }
    .onChange(of: client.state) { state in
      if state == .idle { saved = nil; ownsSession = false }
    }
    .onDisappear {
      transfer?.cancel()
      if ownsSession { client.disconnect() }
    }
    .alert(
      "Pixel Badge", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })
    ) {
      Button(tr("ok"), role: .cancel) {}
    } message: {
      Text(error ?? "")
    }
  }

  private var header: some View {
    ZStack {
      Text(tr("device")).font(.system(size: 20, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.72).padding(.horizontal, 98)
      HStack {
        Button {
          expanded.toggle()
        } label: {
          Image(systemName: expanded ? "chevron.backward" : "square.grid.2x2.fill")
            .frame(width: 40, height: 40).background(.white.opacity(0.09), in: Circle())
        }.accessibilityLabel(expanded ? tr("back") : tr("gallery"))
        Spacer()
        Button(action: shop) {
          Image(systemName: "cart").frame(width: 40, height: 40).background(
            .white.opacity(0.09), in: Circle())
        }.accessibilityLabel(tr("shop"))
        if showClose {
          Button {
            dismiss()
          } label: {
            Image(systemName: "xmark").frame(width: 36, height: 40)
          }
          .accessibilityLabel(tr("close"))
        }
      }.padding(.horizontal, 20)
    }.frame(height: 50)
  }

  private func face(_ side: CGFloat) -> some View {
    let linking = client.state == .connecting
    let tint = ready ? mint : (linking ? pink : Color(red: 1, green: 0.38, blue: 0.35))
    return VStack(spacing: 0) {
      HStack(spacing: 7) {
        Image(systemName: ready ? "checkmark.circle" : "antenna.radiowaves.left.and.right")
        Text(ready ? tr("connected") : (linking ? tr("connecting") : tr("disconnected")))
      }.font(.system(size: 14, weight: .medium)).foregroundColor(tint)
        .frame(minWidth: 156, minHeight: 33).background(tint.opacity(0.15), in: Capsule())
      ZStack {
        Image(uiImage: Self.rim).resizable().scaledToFill().clipShape(Circle())
          .shadow(color: .indigo.opacity(0.38), radius: 36)
        if ready, let saved = saved {
          Image(uiImage: saved.preview).resizable().scaledToFill()
            .frame(width: side * 0.8, height: side * 0.8).clipShape(Circle())
        }
        if client.state == .writing {
          Circle().trim(from: 0, to: client.progress).stroke(pink, lineWidth: 3).rotationEffect(
            .degrees(-90))
        }
      }.frame(width: side, height: side).padding(.top, 28)
      Text(ready ? client.name : tr("wear")).font(
        .system(size: 20, weight: .semibold)
      )
      .lineLimit(1).minimumScaleFactor(0.75).padding(.top, 18)
      Group {
        if ready {
          if client.state == .writing {
            Text(tr("sending").replacingOccurrences(of: "…", with: "") + " · \(Int(client.progress*100))%")
          } else if saved != nil {
            Label(tr("saved"), systemImage: "checkmark.circle")
          } else {
            Text(tr("tap"))
          }
        } else if linking {
          Text(tr("checking"))
        } else {
          Button(action: shop) {
            HStack {
              Text(tr("buy"))
              Image(systemName: "arrow.up.right.square")
            }
          }
        }
      }.font(.system(size: 14)).foregroundColor(ready ? mint : pink).frame(minHeight: 40)
    }
  }

  private var gallery: some View {
    LazyVGrid(
      columns: Array(repeating: GridItem(.flexible(), spacing: 24), count: expanded ? 3 : 4),
      spacing: 14
    ) {
      Button {
        panel = .pick
      } label: {
        Circle().fill(
          LinearGradient(
            colors: [.gray, .black, .gray], startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .overlay(Image(systemName: "plus").font(.title2))
        .overlay(Circle().stroke(.white.opacity(0.3), lineWidth: 1))
      }.accessibilityLabel(tr("add"))
      ForEach(items) { piece in
        Button {
          if ready {
            send(piece)
          } else {
            selected = piece
            panel = .pair
          }
        } label: {
          Image(uiImage: piece.preview).resizable().aspectRatio(1, contentMode: .fit)
            .clipShape(Circle()).overlay { if piece.motion { Image(systemName: "play.circle.fill").shadow(radius: 2) } }.overlay(
              Circle().stroke(saved?.id == piece.id ? pink : .white.opacity(0.15), lineWidth: 3))
        }.accessibilityLabel(tr("send"))
      }
    }.padding(.horizontal, 20).padding(.bottom, 12).disabled(busy)
  }

  private var action: some View {
    Button {
      expanded = false
      if client.state == .idle {
        selected = nil
        panel = .pair
      } else {
        client.disconnect()
      }
    } label: {
      Text(
        client.state == .idle
          ? tr("connect")
          : (client.state == .connecting
            ? tr("cancel") : (client.state == .writing ? tr("sending") : tr("disconnect")))
      )
      .font(.system(size: 17, weight: .semibold)).frame(maxWidth: .infinity, minHeight: 54)
      .background(
        client.state == .idle ? pink : Color(red: 0.11, green: 0.11, blue: 0.17), in: Capsule()
      )
      .overlay(Capsule().stroke(.white.opacity(0.2)))
      .shadow(color: client.state == .idle ? pink.opacity(0.32) : .clear, radius: 12)
    }.disabled(client.state == .writing)
  }

  private func add(_ data: Data) {
    Task {
      do {
        let motion = HMBMedia.isMotion(data)
        let jpeg = try await Task.detached {
          if !motion { return try BadgePhoto.prepare(data) }
          guard let frame = HMBMedia.render(data, poster: true) else {
            throw BadgeError("INVALID_PHOTO", "Unsupported media.")
          }
          return frame
        }.value
        guard let preview = UIImage(data: jpeg) else { return }
        items.insert(Piece(bytes: motion ? data : jpeg, preview: preview, motion: motion), at: 0)
        while items.count > 32 || items.reduce(0, { $0 + $1.bytes.count }) > 64 * 1024 * 1024 { items.removeLast() }
      } catch { self.error = BadgeText.failure(error, locale: locale) }
    }
  }
  private func afterPanel() {
    guard let code = pendingCode else {
      selected = nil
      return
    }
    let piece = selected
    selected = nil
    pendingCode = nil
    expanded = false
    guard client.state == .idle else {
      error = tr("busy")
      return
    }
    ownsSession = true
    transfer = Task {
      do {
        try Task.checkCancellation()
        try await client.connect(code)
        if let piece = piece { send(piece) }
      } catch { self.error = BadgeText.failure(error, locale: locale) }
    }
  }
  private func send(_ piece: Piece) {
    expanded = false
    transfer = Task {
      do {
        try Task.checkCancellation()
        if piece.motion { try await client.send(piece.bytes) }
        else { try await client.sendPrepared(piece.bytes) }
        if client.state == .ready { saved = piece }
      } catch { self.error = BadgeText.failure(error, locale: locale) }
    }
  }
  private func shop() {
    do { openURL(try BadgeClient.product(partner: partner)) } catch {
      self.error = BadgeText.failure(error, locale: locale)
    }
  }
}

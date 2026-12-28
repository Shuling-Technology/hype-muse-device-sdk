import AVFoundation
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct PhotoPicker: UIViewControllerRepresentable {
  let done: (Data?) -> Void
  class Delegate: NSObject, PHPickerViewControllerDelegate {
    let done: (Data?) -> Void
    init(_ done: @escaping (Data?) -> Void) { self.done = done }
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
      guard let item = results.first?.itemProvider else {
        done(nil)
        return
      }
      let type = [UTType.gif, .movie, .png, .jpeg].first {
        item.hasItemConformingToTypeIdentifier($0.identifier)
      } ?? .jpeg
      item.loadFileRepresentation(forTypeIdentifier: type.identifier) { url, _ in
        let data = url.flatMap { file -> Data? in
          guard let size = try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize,
                size > 0, size <= BadgePhoto.maxBytes else { return nil }
          return try? Data(contentsOf: file)
        }
        DispatchQueue.main.async { self.done(data ?? Data()) }
      }
    }
  }
  func makeCoordinator() -> Delegate { Delegate(done) }
  func makeUIViewController(context: Context) -> PHPickerViewController {
    var cfg = PHPickerConfiguration()
    cfg.filter = .any(of: [.images, .videos])
    cfg.selectionLimit = 1
    cfg.preferredAssetRepresentationMode = .current
    let picker = PHPickerViewController(configuration: cfg)
    picker.delegate = context.coordinator
    return picker
  }
  func updateUIViewController(_ vc: PHPickerViewController, context: Context) {}
}

struct PairView: View {
  @Environment(\.locale) private var locale
  private func tr(_ key: String) -> String { BadgeText.lookup(key, locale: locale) }
  let sending: Bool
  let done: (String?) -> Void
  @State private var raw = ""
  @State private var scanning = false
  @State private var hint = "enter"
  var body: some View {
    NavigationView {
      ScrollView {
        VStack(spacing: 20) {
          if scanning {
            QRView { value in
              scanning = false
              if let code = value.flatMap(BadgeClient.address) {
                raw = code
              } else {
                hint = "camera"
              }
            }.aspectRatio(1, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 20))
          }
          Text(tr(hint)).foregroundColor(.secondary)
          TextField("AA:BB:CC:DD:EE:FF", text: $raw).environment(\.layoutDirection, .leftToRight).autocapitalization(.allCharacters)
            .disableAutocorrection(true).textFieldStyle(.roundedBorder)
          Button(sending ? tr("both") : tr("connect")) {
            if let mac = BadgeClient.address(raw) {
              done(mac)
            } else {
              hint = "invalid"
            }
          }.buttonStyle(.borderedProminent)
          Button(scanning ? tr("manual") : tr("scan")) {
            if Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription") != nil {
              scanning.toggle()
            } else {
              hint = "camera"
            }
          }
        }.padding(24)
      }
      .navigationTitle(tr("pair")).navigationBarTitleDisplayMode(.inline)
      .toolbar { ToolbarItem(placement: .cancellationAction) { Button(tr("cancel")) { done(nil) } } }
    }.navigationViewStyle(.stack).preferredColorScheme(.dark)
  }
}

private struct QRView: UIViewControllerRepresentable {
  let done: (String?) -> Void
  func makeUIViewController(context: Context) -> Scanner {
    let scanner = Scanner()
    scanner.done = done
    return scanner
  }
  func updateUIViewController(_ controller: Scanner, context: Context) {}
  final class Scanner: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var done: ((String?) -> Void)?
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "com.hypemuse.camera")
    private lazy var preview = AVCaptureVideoPreviewLayer(session: session)
    override func viewDidLoad() {
      super.viewDidLoad()
      preview.videoGravity = .resizeAspectFill
      view.layer.addSublayer(preview)
      AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
        DispatchQueue.main.async {
          guard let self = self, self.done != nil else { return }
          guard granted, let camera = AVCaptureDevice.default(for: .video),
            let input = try? AVCaptureDeviceInput(device: camera), self.session.canAddInput(input)
          else {
            self.finish(nil)
            return
          }
          self.session.addInput(input)
          let output = AVCaptureMetadataOutput()
          guard self.session.canAddOutput(output) else {
            self.finish(nil)
            return
          }
          self.session.addOutput(output)
          output.setMetadataObjectsDelegate(self, queue: .main)
          output.metadataObjectTypes = [.qr]
          self.queue.async { [session = self.session] in session.startRunning() }
        }
      }
    }
    override func viewDidLayoutSubviews() {
      super.viewDidLayoutSubviews()
      preview.frame = view.bounds
    }
    override func viewDidDisappear(_ animated: Bool) {
      super.viewDidDisappear(animated)
      done = nil
      queue.async { [session] in session.stopRunning() }
    }
    func metadataOutput(
      _ output: AVCaptureMetadataOutput, didOutput objects: [AVMetadataObject],
      from connection: AVCaptureConnection
    ) {
      if let code = (objects.first as? AVMetadataMachineReadableCodeObject)?.stringValue {
        finish(code)
      }
    }
    func finish(_ code: String?) {
      let callback = done
      done = nil
      callback?(code)
    }
  }
}

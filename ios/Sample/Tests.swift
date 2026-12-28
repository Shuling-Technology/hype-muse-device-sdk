import HypeMuse
import UIKit
import ImageIO
import XCTest

final class BadgeTests: XCTestCase {
  @MainActor func testHeadlessRefusesUnpairedWrites() async {
    let client = BadgeClient.shared
    do {
      try await client.connect("https://example.net")
      XCTFail("Unexpected connection")
    } catch { XCTAssertEqual((error as? BadgeError)?.code, "BAD_TARGET") }
    do {
      try await client.send(Data([0]))
      XCTFail("Unexpected write")
    } catch { XCTAssertEqual((error as? BadgeError)?.code, "NOT_READY") }
    client.disconnect()
    XCTAssertEqual(client.state, .idle)
  }

  func testLocalizedScreenResources() {
    for id in ["en","en_GB","zh_CN","zh_Hant","ja","ko","de","it","pt_BR","fr","es","ar","bn","hi","ru","id","vi","th","tr"] {
      XCTAssertFalse(BadgeText.lookup("connect", locale: Locale(identifier: id)).isEmpty)
      XCTAssertNotEqual(BadgeText.lookup("connect", locale: Locale(identifier: id)), "connect")
      if !id.hasPrefix("en") {
        XCTAssertNotEqual(BadgeText.lookup("device", locale: Locale(identifier: id)), "Device", id)
      }
    }
    XCTAssertEqual(BadgeText.lookup("connect", locale: Locale(identifier: "zh_TW")), "連線")
    XCTAssertEqual(BadgeText.lookup("connect", locale: Locale(identifier: "cmn")), "连接")
    XCTAssertEqual(BadgeText.lookup("device", locale: Locale(identifier: "xx")), "Device")
    XCTAssertEqual(BadgeText.lookup("saved", locale: Locale(identifier: "ja_JP")), "バッジに保存しました")
  }

  func testCodes() throws {
    let code = "https://hype-muse.com/download/?action=connect-device&mac=abcdef012345"
    XCTAssertEqual(BadgeClient.address(code), "AB:CD:EF:01:23:45")
    XCTAssertNil(BadgeClient.address(code + "&mac=abcdef012345"))
    XCTAssertNil(BadgeClient.address(code.replacingOccurrences(of: ".com", with: ".com.example")))
    XCTAssertTrue(
      try BadgeClient.product(partner: "studio_1").absoluteString.contains("utm_source=studio_1"))
    XCTAssertThrowsError(try BadgeClient.product(partner: "user@example.com"))
  }
  func testJPEG() throws {
    let fmt = UIGraphicsImageRendererFormat()
    fmt.scale = 1
    let image = UIGraphicsImageRenderer(size: CGSize(width: 900, height: 300), format: fmt).image {
      renderer in
      UIColor.red.setFill()
      renderer.fill(CGRect(x: 0, y: 0, width: 900, height: 300))
      UIColor.green.setFill()
      renderer.fill(CGRect(x: 300, y: 0, width: 300, height: 300))
    }
    let data = try BadgePhoto.prepare(XCTUnwrap(image.pngData()))
    let decoded = try XCTUnwrap(UIImage(data: data)?.cgImage)
    XCTAssertEqual(decoded.width, 360)
    XCTAssertEqual(decoded.height, 360)
    XCTAssertTrue(HMBTransport.validPhoto(data))
    XCTAssertThrowsError(try BadgePhoto.prepare(Data([1, 2, 3])))
  }

  func testLocalGifAndVideo() throws {
    let source = NSMutableData()
    let gif = try XCTUnwrap(CGImageDestinationCreateWithData(source, "com.compuserve.gif" as CFString, 2, nil))
    for color in [UIColor.blue, UIColor.orange] {
      let image = UIGraphicsImageRenderer(size: CGSize(width: 48, height: 28)).image { c in
        color.setFill()
        c.fill(CGRect(x: 0, y: 0, width: 48, height: 28))
      }
      CGImageDestinationAddImage(gif, try XCTUnwrap(image.cgImage),
        [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 0.5]] as CFDictionary)
    }
    XCTAssertTrue(CGImageDestinationFinalize(gif))
    let animation = source as Data
    let frame = try XCTUnwrap(HMBMedia.render(animation, poster: true))
    XCTAssertEqual(UIImage(data: frame)?.cgImage?.width, 360)
    let clip = try XCTUnwrap(HMBMedia.render(animation, poster: false))
    XCTAssertTrue(HMBMedia.validClip(clip))
    XCTAssertEqual(clip[48], 15)
    let again = try XCTUnwrap(HMBMedia.render(clip, poster: false))
    XCTAssertTrue(HMBMedia.validClip(again))
    XCTAssertFalse(HMBMedia.validClip(clip.dropLast()))
    XCTAssertNil(HMBMedia.render(Data("GIF89abad".utf8), poster: false))
    XCTAssertNil(HMBMedia.render(Data("#EXTM3U\nhttps://example.invalid/x.ts".utf8), poster: true))
  }
}

# Changelog

All notable changes to the Hype Muse Device SDK are documented here. Dates are those of the annotated tags in Asia/Shanghai time (UTC+8).

## [v0.3.0] - 2026-12-28

- Added offline GIF and video previews and send-time media conversion to the Swift, Kotlin, React Native, and Flutter SDKs. The existing image parameters also accept local GIFs and videos. On sending, the phone converts motion media into a silent 360×360, 15 fps MJPEG AVI and transfers it over Bluetooth.
- Updated all 19 integration guides with offline media conversion instructions and added a 30-second Device walkthrough with English and Chinese captions. The walkthrough uses simulated Bluetooth and badge responses.
- Added [`ios/prepare_media.rb`](https://github.com/Shuling-Technology/hype-muse-device-sdk/blob/v0.3.0/ios/prepare_media.rb) to prepare FFmpegKit for iOS. Host apps must run it before `pod install`; the included sample Podfiles run it automatically. Android resolves the media dependency through Gradle.
- Flutter integration is now documented as a local path dependency on `vendor/hype-muse-device-sdk`, replacing the previous Git dependency example.
- Each source file and generated AVI is limited to 32 MiB, with no automatic trimming. GIF and video playback requires badge firmware with AVI playback support.

## [v0.2.1] - 2026-12-28

- Localized the Device and pairing screens in 19 locale options, including US and UK English and Simplified and Traditional Chinese. Unsupported locales fall back to English.
- Added integration guides for the additional locale options, bringing the total to 19.
- Localized permission prompts in the iOS sample apps.
- Removed the bundled gallery photos, so a fresh install starts with an empty gallery. Updating preserves the user's own imports.
- Added `tool/localize.js` to generate and verify localized resources from the source catalogs.

## [v0.2.0] - 2026-12-26

- Added standalone Swift and Kotlin SDKs and a React Native adapter alongside Flutter. Native apps do not need Flutter.
- Provided a built-in Device screen and headless APIs for offline Bluetooth photo transfer across the four integrations, with an embeddable Flutter Device page.
- Limited Android image decoding size and added tests for center-crop colors.
- Reused preview JPEGs and added coverage for invalid transfers.
- Aligned React Native cleanup with its runtime selector and documented all four partner integrations.

## [v0.1.0] - 2026-12-25

- Initial standalone Flutter SDK preview for offline delivery of still images to Hype Muse Pixel Badge over Bluetooth on iOS and Android.
- Included round previews, pairing by printed Bluetooth address or QR code, a provided bottom sheet, and a headless transfer API.
- Converted local images to 360×360 JPEG on the phone, without requiring a Hype Muse account or internet connection for transfer.
- Added a Chinese integration guide for partner developers.

[v0.3.0]: https://github.com/Shuling-Technology/hype-muse-device-sdk/compare/v0.2.1...v0.3.0
[v0.2.1]: https://github.com/Shuling-Technology/hype-muse-device-sdk/compare/v0.2.0...v0.2.1
[v0.2.0]: https://github.com/Shuling-Technology/hype-muse-device-sdk/compare/v0.1.0...v0.2.0
[v0.1.0]: https://github.com/Shuling-Technology/hype-muse-device-sdk/tree/v0.1.0

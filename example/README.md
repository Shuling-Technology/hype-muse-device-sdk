# Pixel Badge demo

Run `flutter pub get` and `flutter run` from this directory. Select your signing team and bundle ID for iOS hardware.

A new install starts with an empty gallery. Tap **+** to choose a JPEG, PNG, GIF or supported video on the phone. Tap a thumbnail to preview it, then choose **Connect & send**. Scan the badge QR code or enter its address. Verify the file in the badge album. The example keeps personal imports in app-private storage across launches.

The Device screen follows the host language. See the [19 language options and integration guides](../README.md#integration-guides) for the full screen and headless APIs.

[Watch the walkthrough](../docs/media/device-demo.mp4) with simulated Bluetooth. The Flutter demo keeps local copies of imported media, including the original GIF or video and its poster. Long-press a thumbnail to remove the copy.

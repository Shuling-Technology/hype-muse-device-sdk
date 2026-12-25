# Native integration inventory

This integration preview includes the JieLi libraries used by Hype Muse. Vendor terms continue to apply. Verify third-party integration and redistribution rights before distributing code or binaries.

- iOS links the XCFrameworks in `ios/Frameworks` using CocoaPods. `ios/Core/HMBTransport` owns BLE connection, verification and album operations. The HypeMuse pod exposes SwiftUI and the native client. The Flutter plugin exposes the same transport through a separate pod. Install only one of these pods.
- Android resolves six fixed AARs from the bundled Maven directory. Coordinates and AndroidX dependencies are in `android/transport.gradle`. The library requires Bluetooth device authentication. Authentication failures, including timeouts, terminate pairing.
- React Native wraps the Swift and Kotlin implementations. The local npm archive contains no vendor frameworks or AARs. Retain the matching native sources and libraries in the host checkout.
- The vendor SDK maintains global Bluetooth state. Avoid a second instance, simultaneous app-native JieLi sessions, or duplicates of these frameworks in the same app.
- Repository visibility does not grant distribution rights. Keep signing keys, store credentials and customer artwork outside this project.

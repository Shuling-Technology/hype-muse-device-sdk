# Native integration inventory

This private distribution includes the JieLi libraries used by Hype Muse. Vendor terms continue to apply. Verify third-party integration and redistribution rights before granting an outside partner access or shipping binaries.

- iOS links the XCFrameworks in `ios/Frameworks` using CocoaPods. The source bridge implements the FlutterPlugin interface and relies on the vendor's BLE connection, verification and album operations.
- Android resolves six fixed AARs from the bundled Maven directory. Coordinates and AndroidX dependencies are in `android/build.gradle`. The library requires Bluetooth device authentication. Authentication failures, including timeouts, terminate pairing.
- The vendor SDK maintains global Bluetooth state. Avoid a second instance, simultaneous app-native JieLi sessions, or duplicates of these frameworks in the same app.
- Repository access is private. Keep signing keys, store credentials and customer artwork outside this project.

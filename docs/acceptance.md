# Partner pilot checklist

Use a spare badge with room for new files and a test image you have permission to transmit. Confirm all of the following on a physical iPhone and Android device. A successful build or mocked response does not establish hardware compatibility.

Run both modes for each supported host. Record Swift on iOS, Kotlin on Android, React Native on both and Flutter on both. Use separate sessions to avoid sharing a connection.

1. Verify an empty gallery on a new install, and retained personal imports after an upgrade. Choose a landscape image, a portrait and a transparent PNG. Check centering, orientation and the black background. Confirm the preview matches the round crop.
2. With Wi-Fi and mobile data off, keep Bluetooth enabled. Enter the address printed on the badge. Confirm the selected artwork appears in its album after completion. Repeat with its QR code.
3. Deny Bluetooth and camera permissions separately. Confirm manual entry and closing the scanner work. A denied Bluetooth permission must not report success.
4. Use a second badge nearby. Confirm only the selected badge receives a file. Reject non-device QR codes without navigating to their URLs.
5. During transfer, switch the badge off. Check the error, inspect the badge for a partial or completed write and retry manually only when appropriate. Repeat with a full badge. Confirm that rapid taps never start parallel writes.
6. Restore internet, press the shopping cart or **Buy on website** and verify the official product page and the partner UTM slug. No purchase is needed.
7. Close the full Device screen and reconnect with the headless API. Send a second image. Verify the result callback resolves only after the write completes. Disconnect and confirm an unpaired send fails.
8. For RN, use the packaged adapter in a native rebuild, confirm all five methods are linked, then deny nearby device access on Android. Confirm cancellation, back navigation and a new session work after returning to the partner app.
9. Switch the app between English, Traditional Chinese and Arabic. Confirm the QR camera fallback, manual address, Bluetooth status, connection controls and send result use the selected language. Verify the Arabic layout mirrors while the hexadecimal address reads left to right.

10. Try an animated GIF with unequal delays, a landscape MP4 with sound and a portrait MOV. Try both a picker import and a host byte export. Confirm a play marker and first-frame poster, then switch off internet access before sending. Verify moving frames on the physical display at 360 × 360, 15 fps with no audio. Check the original is unchanged.
11. Reject corrupt, unsupported and oversized files. Test a source under 32 MiB whose AVI exceeds the limit. Confirm there is no partial success, poster-only transfer or automatic retry. Disconnect while encoding and reconnect to a different badge. It must receive nothing from the previous session.
12. With Flutter persistence enabled, reopen offline and send the original motion again. Remove the import and confirm the poster and its source copy are removed together. Check interrupted and successful sends for temporary files.

Record phone model, OS, badge firmware, transfer time and outcome. Exclude customer images, QR payloads and Bluetooth addresses from shared logs.

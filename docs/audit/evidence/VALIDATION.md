# Validation records

20 December 2026. Baseline daffb446624d39e3b216df5d166ac590e87edc88. Existing tests ran on source files from the captured working tree, with APPDATA redirected to ignored audit-specific directory. Clean archive import used git archive HEAD and Expand-Archive into ignored directory. Commands use placeholder Godot executable path for portability. Actual results below were transcribed from local logs, omitting host paths, private device identifiers and raw environment details.

## Godot

Godot 4.7.2.stable.official.ed1daf0bf, Windows NT 10.0.26300, pwsh 7.6.9. Windowed renderer OpenGL 3.3 NVIDIA 621.01 Compatibility, GeForce RTX 5080.

```powershell
& $godot --headless --editor --import --path .
& $godot --headless --path . --quit-after 10
pwsh -NoProfile -File tools/run-tests.ps1 -Godot $godot
& $godot --path . --resolution 640x320 --script tests/dragon_adventure_smoke.gd
& $godot --path . --resolution 405x720 --script tests/smoke.gd
& $godot --path . --resolution 405x720 --script tests/midi_all_modes.gd
```

Import and startup each exit 0; repeated in clean archive exit 0. Both import logs warned "Unable to open Android 'build-tools' directory" and reported "Safe save failed" in FileAccess Windows _close. The environment had restricted settings/cache access. Cause not isolated; editor still completed resource reimport and startup. Initial local clone attempt blocked by sandbox Git shell; clean git archive successfully extracted instead.

| Headless entry | Reported checks and result |
|---|---|
| arpeggio_smoke | 8199, 0 failures |
| circle_smoke | 0 failures |
| dragon_adventure_smoke | 392, 0 failures |
| harmony_smoke | 1330, 0 failures |
| interval_smoke | 114189, 0 failures; 6912 generated questions |
| key_signature_smoke | 5462, 0 failures |
| melodic_reading_smoke | 704826, 0 failures; 3840 seeded configurations, 3 consecutive phrases each |
| midi_all_modes | 441, 0 failures |
| midi_diagnostics_smoke | 25, 0 failures |
| midi_reconnect_smoke | 28, 0 failures |
| midi_ui_smoke | 77, 0 failures; 4 ObjectDB instances leaked, 2 resources still in use |
| musical_input_smoke | 32, 0 failures; 5 ObjectDB instances leaked, 2 resources still in use |
| smoke | 0 failures, automatic advance 2242.4 ms after final key |
| staff_smoke | 12592, 0 failures; 576 eligibility configurations |
| triad_smoke | 20756, 0 failures |
| workspace_smoke | 256, 0 failures |
| Runner | **16 tests run, 0 failed, exit 0** |

| Graphical run | Result |
|---|---|
| Dragon 640×320 | 400 checks, 0 failures, exit 0 |
| Core smoke 405×720 | 0 failures, exit 0 |
| MIDI All Modes 405×720 | 469 checks, 0 failures, exit 0 |

Headless warning/error text: "ObjectDB instances were leaked at exit" (4 or 5) and "2 resources still in use at exit". These are engine lifecycle warnings/errors despite successful assertions. Historic iteration notes also report WAV resource warnings. This audit did not identify specific leaked objects.

### Desktop audio from graphical core smoke

Actual existing test output, WASAPI 44100 Hz (digital output, no physical instrument or microphone): automatic advance 2256.8 ms after final key; key envelope 268.7 ms hold, 345.9 ms release, -22.7 dB final taper, 3.6% max gain deviation, 0% attack deviation. Edge steps -98.9 dBFS near key release, -130.4 dBFS at triad onset, -199.7 dBFS near triad release. Mixed audio keys 625.3 ms, digital gap 361.5 ms, triad onset 986.8 ms, attack spread .02 ms, listening 1263.2 ms, peaks -1.00 dBFS overall/-4.67 dBFS triad. Canceled mix 381.5 ms key sound before silence; Free Piano ten held voices/24 repeats peak -1.60 dBFS. These describe specific sample/timing tests, not end-to-end input-to-audio latency. Android latency not measured.

## JVM and plugin

```powershell
& .\android\build\gradlew.bat -p native/bluetooth_midi testReleaseUnitTest stageGodotPlugin --rerun-tasks --console=plain
```

Initial attempt exit 1 due to Gradle wrapper cache lock permission. Retry with installed SDK/cache access: exit 0, BUILD SUCCESSFUL in 12s, 33 tasks executed. XML results MidiOpenAttemptTest 8 tests, 0 errors/failures/skipped; MidiStreamParserTest 7 tests, 0 errors/failures/skipped. Stage AAR task executed. AGP warning recommends newer plugin for compileSdk 36 (8.6.1 tested up to 35); BluetoothMidiPlugin.java uses/overrides deprecated API. No native hardware validation.

## Existing APK (not built during audit)

Filename NiksPiano-0.7.20-dragon-adventure-debug.apk, last modified 13 Dec 2026, 95,321,352 bytes, SHA-256:

`2dc56d38bb64de4e590d62b869e0df0faab9e470236575059b6fe340545f32b3`

```powershell
Get-FileHash $apk
& $aapt dump badging $apk
& $apksigner verify --verbose $apk
```

Verified package com.abadonael.nikspiano, versionName 0.7.20, versionCode 44, compileSdkVersion 36, minSdkVersion 24, targetSdkVersion 36, native-code arm64-v8a. Five Bluetooth/location permissions: BLUETOOTH and BLUETOOTH_ADMIN max 30, ACCESS_FINE_LOCATION max 30, BLUETOOTH_SCAN and BLUETOOTH_CONNECT. Signature verifies, v2 true, v1/v3/v3.1/v4 false, one signer. Only ARM64 libgodot_android.so and libc++_shared.so listed. ZIP contained 396 entries, 50 paths containing dragon_adventure including compiled .gdc and remap/import data. Thus version, architecture and module presence match configuration. No commit metadata or reproducible byte-for-byte export proves exact source identity. The APK used in user's latest Android report has not been independently identified. APK and signing material remain local.

No new APK, phone install or physical MIDI tests performed. No user-private raw logs published.

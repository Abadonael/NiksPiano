# Testing and build

## Requirements and reproducible commands

Use Godot 4.7.2 stable official ed1daf0bf and matching templates, Compatibility renderer. Actual environment Windows NT 10.0.26300, PowerShell 7.6.9, OpenJDK Temurin 17.0.20.1, Gradle wrapper 8.11.1, Android Gradle Plugin 8.6.1, Android SDK compile/target 36, min 24, build-tools 36.1.0, NDK 29.0.14206865. Python 3.14.5 available; FFmpeg only required for optional sample regeneration. Godot editor and template versions must match. See [project settings](../../project.godot), [export preset](../../export_presets.cfg), [native Gradle](../../native/bluetooth_midi/build.gradle).

From checkout root, PowerShell:

```powershell
$godot = 'C:\path\to\Godot_v4.7.2-stable_win64_console.exe'
& $godot --headless --editor --import --path .
& $godot --headless --path . --quit-after 10
.\tools\run-tests.ps1 -List
.\tools\run-tests.ps1 -Godot $godot
& $godot --path . --resolution 640x320 --script tests/dragon_adventure_smoke.gd
& $godot --path . --resolution 405x720 --script tests/smoke.gd
& $godot --path . --resolution 405x720 --script tests/midi_all_modes.gd
```

Open project.godot in editor for interactive play (F5). Tests use test data and synthetic MIDI. Prefer a disposable checkout/profile for repeated testing. Runner only executes scripts extending SceneTree or MainLoop; imported RefCounted helpers run through entry suites.

Android export: install matching Android export templates, JDK 17, SDK Platform 36, build-tools 36.1.0 and NDK 29.0.14206865, Platform-Tools. Accept SDK licenses, configure JDK/SDK in Godot Editor Settings and set JAVA_HOME/ANDROID_HOME for shell. Select Project → Install Android Build Template. This creates ignored android/build including Gradle wrapper and Godot API debug AAR. Compile MIDI plugin from source and stage ignored AAR (copy tasks in Gradle). Android template and AAR are required generated dependencies, excluded from Git.

```powershell
& .\android\build\gradlew.bat -p native/bluetooth_midi testReleaseUnitTest stageGodotPlugin --rerun-tasks --console=plain
New-Item -ItemType Directory -Force builds/android | Out-Null
& $godot --headless --path . --export-debug Android builds/android/NiksPiano-0.7.20-audit-debug.apk
```

Version existing 0.7.20/44, package com.abadonael.nikspiano, ARM64 only, Gradle APK export, min API 24, target 36; GL ES 3.0 device needed. Debug APK signed by local Godot/debug keystore. Choose a local debug key, same key only if upgrading installation; private keys/passwords are not included. Verify APK using aapt dump badging and apksigner verify --verbose. New export may differ from old APK owing to signing/compiler/import/tool state. No application version bump or fresh APK during this audit.

## Results (20 December 2026)

[Evidence](evidence/VALIDATION.md) records output, commands, actual APK manifest and measured desktop audio. On the captured source tree, import/startup returned 0, all 16 headless Godot suites returned success, three windowed runs (Dragon, core smoke, MIDI all modes) returned success, and JVM unit tests/parser-open 15/15 passed with plugin AAR rebuilt. Clean archive of baseline independently imported/launched, exit 0. Both import logs included editor safe-save error and Android build-tools lookup warning in this isolated environment, so no claim of warning-free import. Existing Gradle unit tests initially blocked writing the default cache; rerun with installed SDK and cache access succeeded. AGP 8.6.1 warns tested up to SDK 35; BluetoothMidiPlugin uses deprecated Java API. Godot headless MIDI UI and MusicalInput emitted resource leak errors at exit with passing assertions. No tests edited.

| Entry suite | Meaningful coverage and limits |
|---|---|
| arpeggio_smoke | Generated voicings/inversions/figure ordering and input logic |
| circle_smoke | Scale/triad/key and enharmonic theory, UI flow, touch practice |
| dragon_adventure_smoke | All six resources, round bags, exact pitch, error/pose/magic/stars, unlocks, migration, Player/God, synthetic input, geometry; screenshots saved windowed (no visual assertion) |
| harmony_smoke | Composition, sequence, voicing, patterns, schema migration/recovery, picker callback, UI |
| interval_smoke | Identification/build generation, clefs, interval number/quality and input |
| key_signature_smoke | Order signs, scale and keyed phrase sequences, settings |
| melodic_reading_smoke | Seeded constrained phrases, settings, pagination, audio/input |
| midi_all_modes | Synthetic note attacks for exercises, source switch, valid/invalid pitches, pause/resume and screen layout |
| midi_diagnostics_smoke | Note on/off, channel, velocity, CC and history display |
| midi_reconnect_smoke | Fake bridge reconnect/state, remembered identity and fallback |
| midi_ui_smoke | MIDI panel routing, input visibility, and UI navigation |
| musical_input_smoke | Normalization, answer policy, held key and stale session behavior |
| smoke | Original note/chord/first phrase exercise rules, audio, modes/Free Piano; windowed WASAPI mix capture |
| staff_smoke | Staff pool reach, settings and notation/feedback layout |
| triad_smoke | Triad recognition/build/inversion theory and controls |
| workspace_smoke | Menu, mode settings, selection, Back and orientation |

Native MidiStreamParserTest (7) exercises byte parsing and MidiOpenAttemptTest (8) async open cancellation, cleanup, timeout/order with fake platform. No Android Bluetooth radio stack in JVM test. Headless checks logic and UI node state, not actual pixels; windowed tests add layout and screenshot/audio output coverage. Successful capture does not assert visible effect; especially Forest magic phases (see [08](08_KNOWN_ISSUES_AND_DEBT.md)). Historical broader resolution matrix in README and prior docs, not rerun in full here. Assertion counts are diagnostic, no line/branch coverage metric.

## Android and physical instrument acceptance

No phone or piano used in this audit. Historical 0.7.18 RC2 version check via ADB recorded, no full device acceptance. User recently reports visual issues, but their exact installed APK/phone configuration unconfirmed. Verify version/code/hash, cold start and background/resume, rotation/Back, Bluetooth permission and scanning, Roland FP-30X (or comparable instrument), connect/reconnect/power loss, held notes and CC64, incorrect octave and polyphonic attacks, sound toggle and audible latency, compositions SAF, Dragon profile isolation, all six stage visuals and magic phases at 0/3/7/10 with real input. Record platform/device/driver, expected/observed and captures. Do not equate synthetic MIDI or measured Windows audio with hardware Android latency.

Reproducibility limitations: no CI, export template installed externally, local signing identity, APK provenance unverified, source art editable files and exact generation pipeline incomplete. Inspect the included generated production resources and source; no new APK generated.

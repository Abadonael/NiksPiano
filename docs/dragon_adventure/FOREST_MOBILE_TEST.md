# Forest mobile test — Gates 4.4 and 5

23 December 2026 · Nik's Piano 0.7.21, Android versionCode 45.

## Deliverables and recovery

- [Signed ARM64 debug APK](../../builds/android/NiksPiano-0.7.21-forest-debug.apk), package `com.abadonael.nikspiano`, minimum API 24, target API 36.
- SHA-256 `72E376A9FCEA258B9EC078ED9E7B11F92480D1B865721CA0BD7C7BF8668751F9`. Size 217,071,811 bytes.
- The APK's v2 signature verifies and the signer matches the existing 0.7.20 APK.
- Recoverable production baseline at Git commit `2038b4fe4ce5665dfece77d5483fb7580cceb715` on `audit/0.7.20`, with the [existing 0.7.20 APK](../../builds/android/NiksPiano-0.7.20-dragon-adventure-debug.apk) retained.
- Gates 3, 4.2 and 4.3 explicitly approved. Their source paintings, original review renderers, and registered motion packages are retained in the separate Forest Animation Lab. Its acceptance checklist also records the four deferred visual limitations.

## Implementation

- **Wing underside.** The existing anatomical facing mask selects the original natural membrane pigment on ventral surfaces in all four magic forms. Broad painted veins and softly shaded thickness remain. The powered dorsal layers and their ornaments use the approved compositor and source coordinates. Ventral external sprigs fade using the existing facing mask.
- **Lifecycle.** Candidate C flight and hover, the 17-sample Magic Sneeze cloud with independent airborne and seated reactions, five-key landing, seated and resting endpoints, lying down, rising and takeoff use the approved Gate 3, 4.2 and 4.3 assets and timings.
- **Behavior.** The first wrong answer requests a sneeze, the second requests seating and the third requests rest. Consecutive errors saturate at three. Correct answers request flight, rising through seated when needed. A transition reverses along its current registered painted track and reconciles the latest destination without an animation queue. Further correct notes and active reactions do not restart a movement.
- **Music and magic.** The existing round and input router continue to accept, grade, save and advance notes immediately. Magic moves independently over 1.25 seconds per adjacent form in either direction. The original magic thresholds, note sets, exercises, audio, stars and unlock rules are preserved.
- **Family.** Forest's card now uses the approved seated painting. Forest is the temporary gameplay actor for all six levels, retaining the other five original cards, portraits, obstacles, musical ranges, identities and progression.
- **Mobile resources.** The existing 450-pixel surface tiles are resampled to 300 pixels for the first mobile test. The three large intermediate landing paintings and overlays use half-size textures with their original registration coordinates. A lossless Zstandard frame bundle contains the same four RGBA atlases as the earlier mobile PNG package. All 168 bundles compared byte-for-byte against its decoded pixels. A six-task look-ahead window and reusable GPU textures keep the frame cache bounded. If an airborne sample is late, playback continues using a recent registered sample without delaying input. An exact painted handoff requests its registered frame. The final package also contains 672 stable-phase samples rendered by the existing surface shader, covering the 168 original motion keys at all four magic levels. A two-page texture cache displays these same samples during steady flight and hover, avoiding repeated surface-map uploads. Live transformations, sneezes and exact painted handoffs retain the surface shader.

The asset packager is `tools/package_forest.py` (Python 3.14 and Pillow). Generate the stable-phase pages afterward with `tools/bake_forest_stable.gd` in a graphical Godot Compatibility session. The existing Godot 4.7.2 Compatibility renderer, Android Gradle template and ARM64 export pipeline are retained.

## Verification

| Check | Result |
| --- | --- |
| Final headless regression suite | 16 suites, 0 failures, including 434 Dragon Adventure checks and synthetic MIDI routing. |
| Landscape desktop integration | 438 checks at 640×320 and a final 445 at 960×432, 0 failures, including bounded stable-cache assertions. Screenshots cover selection, touch, MIDI layout, magic, seated and resting, Moon fallback, and God Mode. The resource repack retained all 168 mobile atlas pixel sets, and the 28 rendered cache pages contain all 672 stable samples. |
| Native Bluetooth MIDI plugin | Gradle test and staging tasks successful. Existing JVM reports show 15 tests, 0 failures. |
| Android ARM64 APK on API 37 emulator | Installed, launched, and rendered at 2400×1080 with OpenGL ES 3.1 through the emulator's ARM64 translation. |
| 0.7.20 upgrade | Installed old APK, answered a note and saved three stars, magic 3, streak 1, target and bag. Installed 0.7.21 over it and verified the profile contents matched, then observed the three stars in the upgraded selection. |
| Existing Workspace | Baseline and upgraded screenshots are pixel-identical in the application content area. |
| Touch and magic | 37 accepted touch events in the initial emulator stress test, 25 accepted events in the optimized surface-delivery retest, and 16 rapid alternating touches verified on the delivered APK. These cover rapid wrong/correct alternation and all four magic powers. The test read the saved round after each accepted event to verify the target and magic. |
| Lifecycle | Android captures show first-error airborne reaction, second-error seated, third-error resting, continued rest on a further error and rising/takeoff after a correct answer. God Mode also exercises seated sneeze and power changes during the lifecycle. Automated tests cover forward and reverse magic during each moving stage and repeated input. |
| APK contents | All 320 registered runtime asset files are included, including both 68-frame flight and 100-frame hover sets and the 28 stable-phase pages. |

### Performance observations

Desktop 1280×720 Compatibility stage profile (19 seconds, RTX 5080) for the final stable-cache build presented 2,463 measured frames, mean frame time 7.31 ms, 95th percentile 7.34 ms and maximum 60.59 ms. Engine static allocation peaked at 93.3 MiB and reported texture memory at 136.6 MiB. Six decode tasks and seven decoded frame sets were the observed maxima. The earlier PNG delivery showed a 116.70 ms maximum frame time.

The translated ARM64 emulator has variable throughput. An initial run presented about 58 fps during steady hover and 48.2 fps during mixed touch input, but later measurements were slower. The final ARM64 build averaged 18.1 fps in a 10-second Natural hover measurement, 19.1 fps in Full Bloom hover and 21.4 fps while resting. PSS was about 618 MiB, including the translated runtime, down from about 658 MiB before steady-phase caching. The earlier native x86 validation build averaged 19.2 fps in Natural and 18.6 fps in Full Bloom with about 265 MiB PSS. The final rapid alternating touch test averaged 5.4 fps while all 16 notes updated the saved round correctly. Its ADB command-and-verification median was 261 ms (including emulator transport and file polling). The resting control and native-architecture comparison show similarly low emulator throughput in steady states. Real-device frame-rate and input-latency acceptance remain open.

The Android MIDI panel opened with the expected input-source and permission controls. Its existing dialog header was partially clipped in the tested 2400×1080 landscape viewport. Physical Bluetooth MIDI and the actual phone's sustained frame rate and memory usage require the user's real-device test.

## Known limitations and stop point

The following four artistic limitations are accepted and deferred:

- Held-keyframe stepping and occasional wing-pose cuts at transition handoffs.
- Apparent relative airborne and grounded paw-size differences.
- Minor paw-edge artifacts in existing intermediate paintings.
- Discrete ornament and sprig changes between painted keys.

The mobile-resampled surface artwork is softer at enlarged physical resolutions, and a slow device can skip original 48 Hz wingbeat samples. The original Lab registration and paintings are available for recovery. The Android emulator is useful for layout and input testing, but sustained frame rate, memory and Bluetooth MIDI response on the intended real phone and instrument still require device verification.

Real-device feedback is the next approval point. The remaining five dragons' individual animation production is deferred.

## Evidence

- [Landscape desktop captures](../../builds/screenshots/0.7.21-forest/960x432)
- [Android captures](../../builds/screenshots/0.7.21-forest/android)
- [Final regression log](../../builds/forest-regression-stable.log)
- [Final Android touch trace](../../builds/forest-mobile-final-touch.json)
- [Steady Full Bloom timing](../../builds/forest-mobile-final-full-bloom.log) and [resting control timing](../../builds/forest-mobile-final-rest.log)
- [Desktop profile](../../builds/forest-profile-stable.log)
- [Android build log](../../builds/forest-android-export-stable.log)

# Nik's Piano

Nik's Piano **0.7.20** (Android **versionCode 44**) is an offline piano, music trainer, and chord progression editor built with Godot 4.7.2 and GDScript. It helps learners connect written music to piano pitches, recognize and construct chords and intervals, read melodies, and explore harmony. The Russian-language interface uses the Compatibility renderer, with portrait and landscape layouts.

The project is under active development. Windows supports mouse/touch practice and synthetic MIDI tests. Android ARM64 devices (API 24+, OpenGL ES 3.0) additionally support Bluetooth MIDI. USB MIDI, native desktop MIDI and iOS are outside the current implementation.

## Technical audit

The [independent audit guide](docs/audit/00_AUDIT_GUIDE.md) documents the full implementation, evidence, reproducibility and open issues. It identifies the source baseline, current APK metadata, and limits of automated and device validation. The [feature inventory](docs/audit/01_CURRENT_STATE.md), [architecture](docs/audit/02_ARCHITECTURE.md), [music engine](docs/audit/03_MUSIC_ENGINE.md), [MIDI and audio](docs/audit/04_MIDI_AND_AUDIO.md), [Dragon Adventure](docs/audit/05_DRAGON_ADVENTURE.md), [rendering](docs/audit/06_RENDERING_AND_ASSETS.md), [build and tests](docs/audit/07_TESTING_AND_BUILD.md), [known issues](docs/audit/08_KNOWN_ISSUES_AND_DEBT.md), [source map](docs/audit/09_SOURCE_CODE_MAP.md) and [audit questions](docs/audit/10_AUDIT_QUESTIONS.md) provide the auditor's entry points.

The [0.7.18 RC2 technical snapshot](docs/CURRENT_STATE.md) documents the existing exercise rules, differences between screen and physical keyboard input, architecture, and verification. The [Dragon Adventure iteration notes](docs/dragon_adventure/ITERATION_2.md) cover continuous flight, the six dragons, and the local test profile.

## Run on Windows

In the Godot 4.7.2 Project Manager, import `project.godot` from your checkout. Open the project and press **F5**. Choose a practice mode, set its options, and press **Начать**. Circle of Fifths, Harmony Lab, and Free Piano open from their cards.

You can also run the game directly from PowerShell after the initial resource import.

```powershell
$godot = 'C:\path\to\Godot_v4.7.2-stable_win64_console.exe'
& $godot --path .
```

## Practice and theory

The Workspace offers **По нотному стану**, **По названию**, **Аккорды**, **Мелодии**, **Квинтовый круг**, **Гармоническая лаборатория**, **Свободная клавиатура**, and **MIDI-клавиатура**. See the [current feature inventory](docs/audit/01_CURRENT_STATE.md#feature-inventory) for settings, accepted answers, and verification. The original modes include direct staff/note-name reading, chord finding, triad recognition/construction/inversions, first phrases, melodic reading, arpeggios, harmonic intervals, key signatures, and major/minor Circle of Fifths practice. Staff reading uses treble/bass and ledger lines. Screen and MIDI grading differ where octave matters; Free Piano provides 88 playable pitches.

## Dragon Adventure (experimental)

Open **ⓘ → Dragon Adventure**, choose Forest to read C4–F4 in treble clef, then progressively unlock Sun, Flower, Cloud, Moon (two octaves), and Crystal (bass). Correct answers advance the world and increase magic; three first-attempt answers give a star. Each dragon keeps its own stars and opens the next at ten stars. Play on screen or connect a Bluetooth MIDI piano via the existing panel. The game enlarges the staff when the instrument connects and restores the screen keys on loss.

Player is the default profile; hold the profile icon for 1.15 seconds to access God Mode with all six dragons, phase/pose controls and separate test progress. Player and God Mode save separately and share MIDI/audio settings. It is an experimental module and may later become a standalone application. Forest has partially articulated animations; the other five use whole-character standing portraits. Visible magic, edge remnants and Cloud obstacle contrast are open issues. [Implementation and ranges](docs/audit/05_DRAGON_ADVENTURE.md).

## Harmony Lab

Choose **Гармоническая лаборатория** and press **СТАРТ**. Create a composition, reopen one from the library, or browse **Примеры** for seven short listening exercises. Play an example from its detail screen or use **Открыть копию** to save an editable arrangement. **Сравнить звучание** plays the two variants of the bass-motion, major/minor colour, and accompaniment lessons. Each pair uses the same tempo and chord durations.

The editor remembers your choice between **По тактам** and **Список**. Tap a chord to hear its voicing together. Hold and drag any part of a chord, including its continuation across a bar line, to move the event. Tap the pencil to edit the voicing. **Аккорд** plays the written notes once. **С аккомпанементом** uses the displayed effective pattern and event duration. The editor shows whether that pattern comes from the project or the individual event.

The staff shows the actual voicing and adds a bass staff for low pitches when upper notes are present. The chord symbol reflects the sounding inversion. For example, second-inversion C major is **C/G**. Open **Бас** to follow the voicing or select a pitch class, a playable lower octave, and an optional enharmonic spelling. The **⋯** menu contains replacement, insertion, duplication, and confirmed deletion. **Отменить** restores the previous edit.

The picker offers major, minor, diminished, and augmented triads on a twelve-note grid. **Другое написание** offers the alternate spellings of the selected pitch class, such as C♯ and D♭. Tap the staff card, or tap the current root or chord quality again, to hear the selected voicing. **Свой аккорд** lets you name and select two to six exact piano pitches from A0 to C8. A catalog chord tone chosen as a slash bass moves to the lower register. The pitches selected for a custom chord are kept as entered.

The performance selector sets the composition default. Chord events occupy one, two, or four beats in 4/4. Tempo ranges from 40 to 200 BPM. Each of the one, two, or four passes ends at the exact composition boundary, including a partial final measure. Loop playback starts the next pass at that same boundary.

| Performance | Attacks within each event |
| --- | --- |
| Одновременно | One block attack at the start. |
| Удары по долям | The complete voicing on every beat. |
| Перебор | The voicing ascending and descending in eighth notes. |
| Бас + аккорд | Bass on odd beats and accompaniment on even beats. An explicit bass keeps its register. Otherwise the lowest voicing note moves down an octave when available. |
| Бас Альберти | Low–high–middle–high in eighth notes, using the selected spacing and inversion. Catalog triads without a separate bass move down an octave when their lowest note is at or above C4. Other voicings that lack three distinct triad tones display a message and sound as a block. |

The app saves to `user://compositions/` after a short delay and flushes pending edits when leaving the editor or backgrounding. It verifies a temporary file before replacing the saved file, keeps a backup, and preserves damaged files that it encounters during replacement. **Проект** contains manual save, rename, duplication, export, and confirmed deletion. **Импорт** in the library creates a separate local composition.

### Composition file format

The interchange extension is `.nikspiano.json`. The reader accepts up to 512 KiB of UTF-8 JSON and 512 events per composition. This example shows one event with its chord definition embedded.

```json
{
  "format": "nikspiano-composition",
  "schema_version": 2,
  "id": "2a620e886a5b488b92d0289de87ed401",
  "title": "One chord",
  "created_at": 1795305600,
  "modified_at": 1795305600,
  "bpm": 90,
  "time_signature": [4, 4],
  "repeat": 2,
  "key_context": "F major",
  "default_pattern": "broken",
  "events": [
    {
      "id": "7aa5899028854a44af3f05ce3374d36a",
      "chord": {
        "kind": "catalog",
        "root": "F",
        "quality": "major",
        "pitches": [65, 69, 72]
      },
      "start_beat": 0,
      "duration_beats": 4,
      "voicing": {"base_inversion": 0, "inversion": 1},
      "bass_midi": 57,
      "bass_spelling": "A",
      "sounding_pitches": [57, 65, 72],
      "pattern": null
    }
  ]
}
```

- Composition and event IDs use 32 lowercase hexadecimal digits. Event IDs are unique within a composition. Timestamps are Unix seconds in UTC. Titles have 1–80 characters and optional `key_context` has up to 48 characters.
- `bpm` is an integer from 40 to 200. The time signature is `[4, 4]`. `repeat` is `1`, `2`, `4`, or `0` for continuous looping.
- The ordered `events` start at beat zero. Each `start_beat` equals the sum of preceding `duration_beats`, with allowed durations of 1, 2, and 4. The supported patterns are `attack`, `repeated`, `broken`, `bass_chord`, and `alberti`. A null event pattern inherits `default_pattern`.
- `voicing.base_inversion` describes the selected catalog voicing and `voicing.inversion` describes the actual bass of the resulting catalog chord. Use null for custom chords and for the actual inversion when the explicit bass is outside the triad. `bass_midi` is null with an empty `bass_spelling` for automatic bass, or the exact lower MIDI pitch with its ASCII spelling. `sounding_pitches` records the complete voicing used for block playback and quick audition.
- Catalog definitions use a letter root with an optional ASCII `b` or `#`, one of `major`, `minor`, `diminished`, and `augmented`, and three exact MIDI pitches that match the triad. A custom definition uses `"kind": "custom"`, a name of 1–48 characters, and two to six exact MIDI pitches. All pitches are unique integers from 21 to 108.
- Schema 1 documents migrate in memory to block playback with the same saved pitches, timing, and IDs. The existing file updates when the composition is saved.
- Import assigns a new composition ID and timestamps. It preserves event IDs, musical settings, spellings, durations, and sounding pitches.

Android uses the Storage Access Framework. Choose a local destination such as Downloads and reopen the exported file through **Импорт**. Godot 4.7.2 passes the selected document URI directly to `FileAccess`. If the system picker or a provider fails, the app reports the error and keeps the local project. The APK requires no broad storage access.

## Project structure and credits

- `project.godot`, `main.tscn`, and `free_piano.tscn` define the project and entry scenes.
- `scripts/` contains trainers, piano, audio, settings, navigation, MIDI routing and Harmony Lab. `assets/` contains samples, font, shader, icons and attribution. `default_bus_layout.tres` defines the master limiter.
- `dragon_adventure/` contains the experimental scene, six level resources, round/profile, rendering scripts and art.
- `native/bluetooth_midi/` contains Java 17 Android MIDI plugin source and JVM tests; `addons/bluetooth_midi/` registers the rebuildable AAR. Android SDK 36, AGP 8.6.1, Gradle 8.11.1, JUnit 4.13.2.
- `docs/audit/` contains the English audit and evidence. Historical documentation and concept references remain in `docs/`.
- `tests/` contains the regression suite, `tools/` contains the sample preparation and test runner scripts. The [historical carbon studies](design_refs/README.md) and [Workspace design reference](design-reference/WORKSPACE_IMPLEMENTATION_REFERENCE.md) record earlier UI decisions. Godot excludes tests and design references from the exported app. The audit directory also contains a .gdignore marker.

The acoustic recordings are adapted from [Salamander Grand Piano V3](https://github.com/sfzinstruments/SalamanderGrandPiano) by Alexander Holm, under [CC BY 3.0 Unported](assets/piano/LICENSE.txt). See the [full attribution](assets/piano/ATTRIBUTION.txt). Each of the 88 keys uses one of 30 recordings within one nominal semitone, with fine tuning based on the recorded pitch. The WAV files are included. To regenerate them from the pinned source with Python and FFmpeg, run `python tools/prepare_piano.py`. Pass `--extended-only` to rebuild only the 13 added recordings. Source downloads are cached in the ignored `.godot/checks/piano-source/` directory.

The [Bravura music font](https://github.com/steinbergmedia/bravura) is bundled under the [SIL Open Font License 1.1](assets/Bravura-LICENSE.txt). The information button in the menu opens the offline credits. Android exports include the original [Godot license](assets/Godot-LICENSE.txt) and [copyright notices](assets/Godot-COPYRIGHT.txt) from the engine revision used for 0.5.1.

## Bluetooth MIDI keyboard

On Android, open **Инструменты → MIDI-клавиатура**. Grant the requested permission, choose **Найти устройства**, select a Bluetooth MIDI instrument, and choose **Подключиться**. Choose **Экран** or **MIDI** in the panel. If using a Roland FP-30X, first close Roland Piano App or disconnect the instrument in that app.

The Workspace card remembers the last successfully connected instrument and offers one-tap reconnect. **Диагностика** displays note attacks, releases, and CC64. See the [MIDI and audio pipeline](docs/audit/04_MIDI_AND_AUDIO.md) and [hardware checklist](docs/audit/07_TESTING_AND_BUILD.md#android-and-physical-instrument-acceptance). USB MIDI is outside the current implementation.

## Build the Android debug APK

The debug build supports ARM64 phones with OpenGL ES 3.0 running Android 7.0 (API 24) or newer. Install OpenJDK 17, the export templates matching Godot 4.7.2, and Android SDK Platform 36, Build-Tools 36.1.0, Platform-Tools and NDK 29.0.14206865. Accept the SDK licenses. Set the JDK and SDK paths in **Editor Settings → Export → Android** and use the same local debug keystore as the APK you plan to upgrade. Install the matching Gradle template through **Project → Install Android Build Template**. Set `JAVA_HOME` and `ANDROID_HOME` for the terminal using the same JDK and SDK installations. See [Godot's Android export guide](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_android.html).

Run from the checkout root in PowerShell.

```powershell
$godot = 'C:\path\to\Godot_v4.7.2-stable_win64_console.exe'
& .\android\build\gradlew.bat -p native/bluetooth_midi testReleaseUnitTest stageGodotPlugin
New-Item -ItemType Directory -Force -Path builds/android | Out-Null
& $godot --headless --path . --export-debug Android builds/android/NiksPiano-0.7.20-dragon-adventure-debug.apk
```

To sign with both APK Signature Scheme v2 and v3, run `apksigner sign --ks <debug-keystore> --ks-key-alias <alias> --v2-signing-enabled true --v3-signing-enabled true <apk>` with the same keystore selected for the Godot export. Verify with `apksigner verify --verbose --print-certs <apk>`.

Copy the resulting APK to the phone and open it in the file manager. If prompted, allow installation from that file manager, then tap **Install**. Open **Nik's Piano** from the launcher.

## Run regression checks

See the [current verification results](docs/audit/evidence/VALIDATION.md). On 20 December 2026, 16 headless Godot suites, Dragon/core/MIDI windowed runs, and 15 JVM tests passed. Import and resource-leak warnings are recorded. The broader resolution matrix below is useful for repeating historical checks.

Run these commands from the project directory in PowerShell 7 (`pwsh`). The smoke script covers the practice modes, seeded music-theory checks, held-key input, pagination, settings, and Free Piano. Graphical runs also test mixed audio and save a stereo WAV of the chord transition under `.godot/checks/smoke/0.7.2/`. The 405×900 run exports written exercises to `builds/0.7.2-exercise-examples.md` and captures landscape exercise screenshots.

Use `tools/run-tests.ps1` for headless runs. It sends only scripts whose top-level base is `SceneTree` or `MainLoop` to Godot. Their imported helper scripts are exercised through the suites that use them. Use `-List` for runnable names and `-Test` to run a subset by name.

```powershell
$godot = 'C:\path\to\Godot_v4.7.2-stable_win64_console.exe'
& $godot --headless --editor --import --path .
& $godot --headless --path . --quit-after 10
.\tools\run-tests.ps1 -List
.\tools\run-tests.ps1 -Godot $godot
.\tools\run-tests.ps1 -Godot $godot -Test midi_reconnect_smoke,midi_diagnostics_smoke

foreach ($size in @('320x640', '360x800', '405x720', '405x900')) {
    & $godot --path . --resolution $size --script tests/midi_ui_smoke.gd
    & $godot --path . --resolution $size --script tests/midi_all_modes.gd
}
& $godot --path . --resolution 320x640 --script tests/melodic_reading_smoke.gd
foreach ($size in '320x640', '360x732', '360x800', '405x720', '405x900', '800x1060') {
    & $godot --path . --resolution $size --script tests/workspace_smoke.gd
}
& $godot --path . --resolution 360x732 --script tests/staff_smoke.gd
& $godot --path . --resolution 320x640 --script tests/staff_smoke.gd
& $godot --path . --resolution 320x640 --script tests/smoke.gd
& $godot --path . --resolution 405x720 --script tests/smoke.gd
& $godot --path . --resolution 405x900 --script tests/smoke.gd
& $godot --path . --resolution 320x640 --script tests/circle_smoke.gd
& $godot --path . --resolution 405x720 --script tests/circle_smoke.gd
& $godot --path . --resolution 405x900 --script tests/circle_smoke.gd
& $godot --path . --resolution 320x640 --script tests/harmony_smoke.gd
& $godot --path . --resolution 405x720 --script tests/harmony_smoke.gd
& $godot --path . --resolution 405x900 --script tests/harmony_smoke.gd
& $godot --path . --resolution 720x405 --script tests/harmony_smoke.gd
& $godot --path . --resolution 1280x800 --script tests/harmony_smoke.gd
& $godot --path . --resolution 800x1060 --script tests/harmony_smoke.gd
```

Workspace checks cover the seven modules, practice settings, Back navigation, portrait and landscape changes, and responsive layout. The 360×732 window models the usable portrait area of the tested display configuration reported by a Samsung S23. Current Workspace regression captures go to `builds/screenshots/0.7.3-workspace-regression/`. Staff captures go to `builds/screenshots/0.7.3-staff/`.

The Workspace suite captures the 0.7.5 Melodies selection and all five First Phrases patterns in both clefs under `builds/screenshots/0.7.5-melodies/`. A graphical run starting at 405×720 captures gameplay at 720×405 after rotation.

Circle checks cover every written major and minor key, both enharmonic spellings, minor scales and triads, accidental cancellation, key comparisons, touch on both rings, settings, navigation, and both exercises.

Harmony Lab checks cover root selection, enharmonic spelling, staff-card auditions, voicings and both clefs, both sequence views, effective pattern inheritance, deterministic accompaniment timing, A/B playback and example copies, touch gestures, project recovery, and schema 1 and 2 import and export. The interchange test exercises the system picker callback with a Windows path. The actual Android picker is part of on-device testing. The Melodies, Circle, and Harmony Lab regression captures go to `builds/screenshots/0.7.2-regression/`.

See the [current limitations and debt](docs/audit/08_KNOWN_ISSUES_AND_DEBT.md). Android hardware confirmation, audible latency measurement, APK-to-source identity, several Dragon rendering issues and parts of the pedagogy roadmap remain open. The tracked pedagogy backlog is in [issue #1](https://github.com/Abadonael/NiksPiano/issues/1) and [issue #2](https://github.com/Abadonael/NiksPiano/issues/2).

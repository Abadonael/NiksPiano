# Nik's Piano

Nik's Piano 0.7.17 is an offline piano, music trainer, and chord progression editor built with Godot 4.7.2 and GDScript. It uses the Compatibility renderer, with portrait note training, Circle of Fifths, and Harmony Lab, and landscape piano practice.

## Run on Windows

In the Godot 4.7.2 Project Manager, import `project.godot` from your checkout. Open the project and press **F5**. Choose a practice mode, set its options, and press **Начать**. Circle of Fifths, Harmony Lab, and Free Piano open from their cards.

You can also run the game directly from PowerShell after the initial resource import.

```powershell
$godot = 'C:\path\to\Godot_v4.7.2-stable_win64_console.exe'
& $godot --path .
```

## Practice modes

**Свободная клавиатура** opens an 88-key piano from A0 to C8. It starts near middle C with the viewport locked for immediate multi-touch playing. Slide a finger across the keys to play a glissando. The bottom of the keyboard plays white keys, while the upper area also plays the black keys you cross. Unlock it to swipe the keyboard, tap or drag the mini-map, or resize the keys with − and +. The app remembers the lock, zoom, and viewport position.

**По нотному стану** has an A0–C8 octave map for choosing any combination of registers. The map and the octave labels toggle the same selections. Choose treble, bass, or both independently. Each question uses one clef, and each shuffled cycle covers every eligible pitch in each selected clef. The seven white answer keys identify the note name, and the sound uses the displayed octave.

- **Все ноты** shows one written note for direct recognition.
- **Опорные ноты** uses treble G4, bass F3, and C4 in either clef where the current settings allow.
- **От опорной ноты** shows a muted landmark and asks for one target a second or third above or below it. The target must be in a selected octave. The reference may be in an adjacent octave and must fit the same clef and ledger limit. Both landmark exercises have on-demand hints.

The ledger choices permit staff steps 0–8, −1–9, −3–11, −5–13, and −7–15, measured from the bottom line. At the widest setting bass reaches G1–A4 and treble E3–F6. The map still shows the entire instrument. Higher and lower notes need more space or octave signs, and octave signs are outside the current exercises. The training audio path plays the exact requested MIDI pitches using the existing samples and their pitch scaling.

Version 0.7.2 selections migrate to **Все ноты** with enough ledger room for all previously selected notes. Mixed legacy selections retain their original octave and clef pairs until the learner changes the octave or clef selection or enables all combinations. The original mask stays in the settings file.

**По названию** uses Russian solfege or letter names. The menu remembers its choices in `.piano_settings.cfg` in the Windows project folder.

**Аккорды** offers four exercises with the same 24 major and minor triads.

- **Найди клавиши** asks you to play the three pitch classes of a named chord in either octave. The chord groups filter questions by the number of black keys.
- **Узнай трезвучие** asks you to identify a written root-position triad from four choices. The groups filter the question pool.
- **Построй трезвучие** provides the written root and asks you to play the missing third and fifth in the correct octave.
- **Обращения** asks you to identify root position, first inversion, or second inversion from the lowest note of a named, written triad.

The three notation exercises offer treble and bass clefs with C4–B5 and C2–B3 keyboards respectively. Construction and inversions can repeat a chosen chord or draw from the enabled groups. A correct answer plays the written voicing and advances automatically. The menu button restores portrait orientation.

**Мелодии** offers **Первые фразы**, **Чтение мелодий**, **Арпеджио**, **Гармонические интервалы**, and **Знаки при ключе**. In **Первые фразы**, choose treble (C4–G4) or bass (C3–G3). All four quarter notes appear in one measure. Play them in order at your own pace and press again for a repeated note. The next phrase appears automatically. Shuffled cycles cover ascending steps, descending steps, a change of direction, repeated notes, and a small skip.

**Чтение мелодий** trains melodic contour, motifs and leaps in a fixed major or natural-minor key. Each profile draws complete 8-, 12- or 16-note phrases in quarter notes. The profiles are **Ступени** (third, fifth, 0), **Мотивы** (fifth, octave, 1), **Скачки** (octave, 18 semitones, 2), and **Сложное чтение** (diatonic tenth, 23 semitones, 3). The three limits describe the largest consecutive leap, overall phrase span and ledger-line budget. **Тональность** shows the selected key and its signature directly below the profile. Tap it to choose a key. Open **Настроить чтение** to set the largest leap and ledger-line budget. Changing the key preserves these settings, and changing the profile applies its defaults while preserving the key. The key, clef and overrides are saved across sessions. **Чтение в тональности** under **Знаки при ключе** works on applying and reinforcing the selected major key signature.

In **Гармонические интервалы**, **Узнай интервал** asks the learner to identify two written notes in treble or bass clef. **Построй интервал** gives one written note and asks the learner to play a single higher key on the two-octave piano. Select any combination of seconds through octaves under **Что тренируем**. The seven examples start at C4 in treble or C3 in bass. The independent **Точное определение** checkbox adds major, minor, and perfect qualities, including exercises with sharps and flats. Recognition offers seven interval numbers or four full interval names. A correct answer reveals the full name, shows the second note in Construction, and plays both pitches together when sound is enabled. The next interval appears automatically.

The piano-entry exercises in Melodies use two-octave treble (C4–B5) and bass (C2–B3) keyboards. Longer exercises turn pages automatically. The active target is amber, completed notes are green, and a wrong key sounds and briefly flashes red.

**Квинтовый круг** lets you select major keys on the outer ring and relative minor keys on the inner ring. Compare neighboring keys on either ring to see six shared pitches and the one pitch that changes. From a minor key you can also compare its natural scale with the relative major and see how the same seven pitches work around a different tonic. The shared F♯/G♭ and D♯m/E♭m sector lets you switch notation. The app remembers the sector, ring and spelling.

From a selected key, **Сыграть гамму** opens an ascending and descending scale with an optional **Слушать** preview. In minor, switch from **Натуральный** to **Гармонический** to see and hear the raised seventh in both directions under the same key signature. **Сыграть аккорды** opens I–IV–V–I in major or i–iv–V–i in minor. Play each chord's three written pitches in any order to hear the root-position chord played together. Both exercises use C4–B5 and can be repeated at your own pace. **Все трезвучия** shows the natural- and harmonic-minor collections separately.

The speaker button in the main menu remembers whether sound is enabled. The note modes play the written octave in staff mode and octave 4 in name mode. In chord practice, repeated keys still sound. Playing the same pitch class in the other octave briefly highlights that key without adding to the chord. The final key gets 260 ms to ring. The key voices then release over 350 ms with gradually applied damping and a short taper to silence. After at least 350 ms of silence, a simultaneous root-position triad rooted in octave 4 plays for 1.25 seconds, including a 250 ms fade. Muted chord practice advances after 0.4 seconds.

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
- `scripts/` contains the trainers, piano, audio, and settings code. `assets/` contains the samples, font, shader, and icons. `default_bus_layout.tres` defines the audio buses.
- `tests/` contains the regression suite, `tools/` contains the sample preparation script, and `design_refs/` contains the approved UI references. Godot excludes the tests and references from the exported app.

The acoustic recordings are adapted from [Salamander Grand Piano V3](https://github.com/sfzinstruments/SalamanderGrandPiano) by Alexander Holm, under [CC BY 3.0 Unported](assets/piano/LICENSE.txt). See the [full attribution](assets/piano/ATTRIBUTION.txt). Each of the 88 keys uses one of 30 recordings within one nominal semitone, with fine tuning based on the recorded pitch. The WAV files are included. To regenerate them from the pinned source with Python and FFmpeg, run `python tools/prepare_piano.py`. Pass `--extended-only` to rebuild only the 13 added recordings. Source downloads are cached in the ignored `.godot/checks/piano-source/` directory.

The [Bravura music font](https://github.com/steinbergmedia/bravura) is bundled under the [SIL Open Font License 1.1](assets/Bravura-LICENSE.txt). The information button in the menu opens the offline credits. Android exports include the original [Godot license](assets/Godot-LICENSE.txt) and [copyright notices](assets/Godot-COPYRIGHT.txt) from the engine revision used for 0.5.1.

## Bluetooth MIDI keyboard

On Android, open **Инструменты → MIDI-клавиатура** from the Workspace. Grant the requested permission, choose **Найти устройства**, select a Bluetooth MIDI instrument, and choose **Подключиться**. If using a Roland FP-30X, first close Roland Piano App or disconnect the instrument in that app.

Choose **Экран** or **MIDI** in the connection panel. The global preference applies to Staff Reading, Note Names, Chords, Triad Construction, Melodies (including Arpeggios and Key Signatures), Interval Construction, both Circle of Fifths practice modes, and Free Piano.

- **Найди клавиши** accepts one of each chord tone in any octave and order. The player can enter tones separately or together.
- **По названию** accepts the natural note in any octave. **Порядок знаков** accepts the requested altered pitch class in any octave.
- Staff Reading, Triad Construction, the remaining Melodies studies, Interval Construction, and Circle of Fifths practice require the written pitches. Staff Reading shows the wrong pitch in red or names the played and expected pitches when the notation would not fit.
- Free Piano displays physical attacks and releases on its 88-key keyboard. The instrument supplies the sound for MIDI key presses. Teaching demonstrations still follow the app's sound control.
- Triad Recognition, Inversions, and Interval Recognition use answer buttons. The Circle Explorer and Harmony Lab remain accessible with the instrument disconnected.

The connection stays open across app screens and has a manual disconnect action. Android backgrounding ends the connection. If the instrument disconnects during an exercise, reconnect or choose **Играть на экране** to continue the same question and keep accepted answers. Free Piano clears held-key highlights and retains the current view.

The [Godot Android Plugin v2](https://docs.godotengine.org/en/4.7/tutorials/platform/android/android_plugin.html) discovers the standard BLE MIDI service and lists Bluetooth MIDI 1.0 devices that Android already exposes. It uses [Android MidiManager](https://developer.android.com/reference/android/media/midi/MidiManager) to open the instrument and attach a receiver to its first usable MIDI output port. Scans stop after 12 seconds and connection attempts time out after 18 seconds.

Open **Диагностика** in the connection panel to inspect Note On, Note Off (including Note On with zero velocity) and CC64 sustain. Its 40-entry in-memory log uses elapsed seconds and milliseconds from the first logged event. The bridge preserves Android's monotonic MIDI timestamp in nanoseconds and uses the local monotonic clock when Android supplies zero.

### Galaxy S23 and Roland FP-30X acceptance

1. Open **Инструменты → MIDI-клавиатура**, select **MIDI**, and connect the FP-30X. Start Staff Reading, answer a question, and return to the menu.
2. Open **Найди клавиши**. Play one voicing with the left hand. When the same chord returns, play it with the right hand. Then play a chord with both hands across octaves.
3. In Triad Construction, play a missing tone an octave away, then play the two written notes. In Arpeggios, try a note out of order before playing the written sequence.
4. In Interval Construction, try a wrong octave and then play the written upper pitch. In the Circle of Fifths, open a scale and play the pitches in the displayed order.
5. In Free Piano, hold three keys and release them one at a time. Then hold a chord and turn Bluetooth off. Check that the highlights clear and the view stays in place. Turn Bluetooth on and reconnect from the recovery panel.
6. In **Найди клавиши**, enter one correct tone, disconnect, reconnect, then finish the same chord. Switch to **Экран** and verify touch playing and sound.

## Build the Android debug APK

The debug build supports ARM64 phones with OpenGL ES 3.0 running Android 7.0 (API 24) or newer. Install OpenJDK 17, the export templates matching Godot 4.7.2, and Android SDK Platform 36, Build-Tools 36.1.0, Platform-Tools and NDK 29.0.14206865. Accept the SDK licenses. Set the JDK and SDK paths in **Editor Settings → Export → Android** and use the same local debug keystore as the APK you plan to upgrade. Install the matching Gradle template through **Project → Install Android Build Template**. Set `JAVA_HOME` and `ANDROID_HOME` for the terminal using the same JDK and SDK installations. See [Godot's Android export guide](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_android.html).

Run from the checkout root in PowerShell.

```powershell
$godot = 'C:\path\to\Godot_v4.7.2-stable_win64_console.exe'
& .\android\build\gradlew.bat -p native/bluetooth_midi testReleaseUnitTest stageGodotPlugin
New-Item -ItemType Directory -Force -Path builds/android | Out-Null
& $godot --headless --path . --export-debug Android builds/android/NiksPiano-0.7.18-midi-all-modes-debug.apk
```

To sign with both APK Signature Scheme v2 and v3, run `apksigner sign --ks <debug-keystore> --ks-key-alias <alias> --v2-signing-enabled true --v3-signing-enabled true <apk>` with the same keystore selected for the Godot export. Verify with `apksigner verify --verbose --print-certs <apk>`.

Copy the resulting APK to the phone and open it in the file manager. If prompted, allow installation from that file manager, then tap **Install**. Open **Nik's Piano** from the launcher.

## Run regression checks

For 0.5.1, a fresh Windows import and startup check passed. The smoke suite reported zero failures headlessly and at 320×640, 405×720, and 405×900, including mixed-audio checks in the graphical runs.

Run these commands from the project directory in PowerShell. The smoke script covers the practice modes, seeded music-theory checks, held-key input, pagination, settings, and Free Piano. Graphical runs also test mixed audio and save a stereo WAV of the chord transition under `.godot/checks/smoke/0.7.2/`. The 405×900 run exports written exercises to `builds/0.7.2-exercise-examples.md` and captures landscape exercise screenshots.

```powershell
$godot = 'C:\path\to\Godot_v4.7.2-stable_win64_console.exe'
& $godot --headless --editor --import --path .
& $godot --headless --path . --quit-after 10
& $godot --headless --path . --script tests/workspace_smoke.gd
& $godot --headless --path . --script tests/midi_diagnostics_smoke.gd
& $godot --headless --path . --script tests/musical_input_smoke.gd
& $godot --headless --path . --script tests/midi_ui_smoke.gd
& $godot --headless --path . --script tests/midi_all_modes.gd
foreach ($size in @('320x640', '360x800', '405x720', '405x900')) {
    & $godot --path . --resolution $size --script tests/midi_ui_smoke.gd
    & $godot --path . --resolution $size --script tests/midi_all_modes.gd
}
& $godot --headless --path . --script tests/melodic_reading_smoke.gd
& $godot --path . --resolution 320x640 --script tests/melodic_reading_smoke.gd
foreach ($size in '320x640', '360x732', '360x800', '405x720', '405x900', '800x1060') {
    & $godot --path . --resolution $size --script tests/workspace_smoke.gd
}
& $godot --headless --path . --script tests/smoke.gd
& $godot --headless --path . --script tests/staff_smoke.gd
& $godot --path . --resolution 360x732 --script tests/staff_smoke.gd
& $godot --path . --resolution 320x640 --script tests/staff_smoke.gd
& $godot --path . --resolution 320x640 --script tests/smoke.gd
& $godot --path . --resolution 405x720 --script tests/smoke.gd
& $godot --path . --resolution 405x900 --script tests/smoke.gd
& $godot --headless --path . --script tests/circle_smoke.gd
& $godot --path . --resolution 320x640 --script tests/circle_smoke.gd
& $godot --path . --resolution 405x720 --script tests/circle_smoke.gd
& $godot --path . --resolution 405x900 --script tests/circle_smoke.gd
& $godot --headless --path . --script tests/harmony_smoke.gd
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

## Known limitations

The interface is in Russian. Harmony Lab supports one ordered chord sequence per composition in fixed 4/4. The editor exposes the composition-wide performance style. An event override supplied in a valid file is preserved and played.

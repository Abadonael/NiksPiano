# Current application state

Nik's Piano 0.7.20 is a Russian-language offline piano and trainer, with a chord progression editor. Compatibility renderer, 720×1280 base viewport, portrait/landscape set programmatically. Windows desktop/editor and Android ARM64 are relevant platforms. No iOS implementation, desktop native MIDI, USB MIDI, microphone recognition, network service or account system.

## Feature inventory

Original musical exercises remain as in 0.7.18 RC2 (review the baseline diff against 7afa88d). The table records implemented behavior, covered in the automated suites in [07](07_TESTING_AND_BUILD.md). Physical MIDI delivery and Android display/audio remain unverified in this audit.

| Feature | Actual behavior and input | Verification |
|---|---|---|
| Staff reading | One note/clef, selectable register and reach; screen natural letter, MIDI exact pitch | staff_smoke, smoke, midi_all_modes |
| Note names | Russian solfège or C–B; seven screen naturals, MIDI same letter across octaves | smoke, midi_all_modes |
| Chords: find keys | 24 major/minor triads, groups by black-key count; any order, duplicate pitch classes ignored | smoke, midi_all_modes |
| Triad recognition | Four names, written root-position triad; choice button | triad_smoke |
| Triad construction | Given root; exact third/fifth in either order; root/repeats ignored | triad_smoke |
| Inversions | Identify root/first/second inversion by button | triad_smoke |
| First phrases | Four written pitches in order, five motifs; treble C4–G4 or bass C3–G3 | melody_smoke/smoke |
| Melodic reading | Major or natural minor, 8/12/16 attacks, profiles and leap/ledger constraints, pagination | melodic_reading_smoke |
| Arpeggios | Selected/mixed triads and inversions, 4/7 attacks, ascending/descending/both, exact order | arpeggio_smoke |
| Harmonic intervals | Seconds through octaves; identify number or quality by choice, construct exact upper pitch | interval_smoke |
| Key signatures | Accidental order (pitch class), major scale (ordered exact pitches), reading in key | key_signature_smoke |
| Circle of Fifths | Major/minor keys, enharmonics, comparison, scales (natural/harmonic minor) and triad progressions | circle_smoke |
| Harmony Lab | Editable chord sequence in 4/4, custom/catalog voicings, bass, accompaniment patterns, examples, import/export | harmony_smoke/core |
| Free Piano | A0–C8 scrollable keyboard, touch hold/release, MIDI visual key state | smoke/free_piano_smoke |
| MIDI panel | Android BLE discovery/connect/disconnect, diagnostics, last-device reconnect; synthetic on Windows | midi_* suites and JVM tests |
| Settings | Local ConfigFile, sound, source, exercise settings and migration | smoke, workspace_smoke |
| Dragon Adventure | Six level resources, exact single-note answers, touch keyboards, independent progress, test profile and transitional animations | dragon_adventure_smoke; visuals reported problematic |

[Music](03_MUSIC_ENGINE.md) details rules and [Dragon](05_DRAGON_ADVENTURE.md) the experimental module. Main screen uses Workspace with seven learning/tools cards plus MIDI access. Dragon is entered through About. Player starts with Forest and sequentially unlocks dragons. God Mode exposes all six and debug controls, with separate saved progression.

## Persistence and limitations

Local settings remember exercise options, sound and last Bluetooth name/address when available. Original exercise progress generally session-scoped. Harmony compositions use local JSON and OS file picker (Android Storage Access Framework). Dragon persists active level progress, unlocked stages and selected dragon across entries. No broad storage permission, Internet permission or user data backup requested by export. Bluetooth requires permissions according to Android API.

Incomplete/deferred: reference-note staff exercises, full simultaneous grand staff training, unknown-chord recognition, expanded chromatic exercises, curriculum analytics/campaign, USB MIDI/iOS, individual-event accompaniment editor UI (data supports override). Dragon's five non-Forest rigs and unique worlds remain artistic work. Moon two-octave design may inform a later original exercise. [Issues and debt](08_KNOWN_ISSUES_AND_DEBT.md) records defects and uncertainties.

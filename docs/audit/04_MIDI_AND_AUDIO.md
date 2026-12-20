# MIDI and audio

## Android MIDI path

Native sources in [native/bluetooth_midi](../../native/bluetooth_midi/) implement Godot v2 plugin NiksBluetoothMidi. [AndroidManifest.xml](../../native/bluetooth_midi/src/main/AndroidManifest.xml) declares optional BLE and MIDI features, Bluetooth permissions through API 30 with location, and BLUETOOTH_SCAN (neverForLocation), CONNECT on API 31+. [export_plugin.gd](../../addons/bluetooth_midi/export_plugin.gd) stages compiled library into Gradle export. Java [BluetoothMidiPlugin](../../native/bluetooth_midi/src/main/java/com/abadonael/nikspiano/midi/BluetoothMidiPlugin.java) uses Android MidiManager and BLE scans; accepts TYPE_BLUETOOTH only, opens a single device/first working output port, closes stale resources. [MidiOpenAttempt](../../native/bluetooth_midi/src/main/java/com/abadonael/nikspiano/midi/MidiOpenAttempt.java) owns asynchronous open attempts, timeout/cancel and cleanup. [MidiStreamParser](../../native/bluetooth_midi/src/main/java/com/abadonael/nikspiano/midi/MidiStreamParser.java) parses MIDI 1.0 byte streams, running status and interleaving. No USB/desktop MIDI, UMP or MIDI output.

Worker HandlerThread serializes scans, device callbacks and port/open lifecycle; Android UI permissions run on main Handler. emitSignal delivery is scheduled on Godot render thread. Session identifiers, native monotonic receive time and timestamp guard against late messages; no quantitative latency bound. On activity pause search/open/connection are closed, resume restores availability. Manual reconnect required. Native failure/disconnect signals drive UI error/recovery; settings store last name, Bluetooth identity if validated, transport and chosen input separately. Quick reconnect looks up exact saved identity among Android devices then scans; no matching by display name or launch auto-connect. One instrument at a time.

## Event route

[MidiInput](../../scripts/midi_input.gd) _receive_from_native filters native session and forwards signal, _remember_device persists successful metadata. [MusicalInput](../../scripts/musical_input.gd) _receive_midi normalizes channel 1–16 and note events:

```gdscript
event.kind = Event.Kind.NOTE_ON if (status & 0xF0) == 0x90 and second > 0 else Event.Kind.NOTE_OFF
event.set_pitch(first)
event.velocity = second
```

CC messages separately normalized; CC64 diagnostics display pedal without altering grading or sustain simulation. [InputRouter](../../scripts/input_router.gd) suppresses duplicate held attack, clears on release/session change and compares received_ns with question threshold, then checks source, accepted kind, suspension and active visibility. [MidiDiagnostics](../../scripts/midi_diagnostics.gd) displays up to 40 recent events in memory. [main.gd](../../scripts/main.gd) manages modal panel, pause/resume and screen fallback for core modes. Dragon Flight auto-switches at connection state regardless of global selection, hides screen keyboard and expands staff, then restores touch on loss. Synthetic tests validate these differences. Physical instrument supplies its own sound for MIDI attacks. Button playback/audition and feedback in some modes may still play app sound (inspect each controller).

## Sample audio

[PianoAudio](../../scripts/piano_audio.gd) shared by root and exercises. Preloads WAV samples from Salamander Grand Piano V3 (30 recordings, 88 playable pitches via nearest sample and fine tuning); no synthesizer or streaming network. AudioStreamPlayer stream playback, round-robin 10 short key voices (-3 dB), 3 triad voices (-6 dB), 64 Free Piano voices (-12 dB), Harmony grows 64 to 192. Free Piano tracks pointers/voice stealing, 65 ms minimum attack, 350 ms release. Fade/release tweens and stop on sound toggle; shared master hard limiter ceiling -1 dB in [default_bus_layout.tres](../../default_bus_layout.tres). [prepare_piano.py](../../tools/prepare_piano.py) uses pinned source and FFmpeg; bundled samples allow builds without regeneration. Playback does not use incoming MIDI velocity as sample volume.

No explicit Android low-latency AudioTrack path or device calibration found. Potential delay sources include BLE intervals, Android callback and worker scheduling, Godot frame handoff, audio stream buffering/mix, device output path, and frame stalls (save/asset processing). These are hypotheses. Historic Pixel 5 delay report and investigation referenced in [prior state](../CURRENT_STATE.md); no verified Android measurement or resolution appears in available tracked history. Historic Windows WASAPI mixed audio tests measured output transitions (see [mixed_audio.gd](../../tests/mixed_audio.gd), smoke/harmony tests); they do not measure key-to-speaker latency on Android. No new physical timing measurement performed.

## Coverage gaps

JVM parser/open attempt tests simulate input and cancellation; Godot MIDI smoke tests use native signals/fake bridge. Physical BLE advertisements, permission dialogs, hardware timing, connection drops with held keys, exact device acoustic synchronization and platform suspend/resume remain unverified. Run diagnostics on Android with a real instrument and record note/release/CC64, reconnect, source switch, rejected stale events, lost permission, transport interruption and subjective latency. For measured latency use recorded physical actuation/audio signal and characterize distributions rather than infer from callback time.

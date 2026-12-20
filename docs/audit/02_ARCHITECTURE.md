# Architecture

## Runtime topology

[project.godot](../../project.godot) runs [main.tscn](../../main.tscn), a Control-root scene controlled by [main.gd](../../scripts/main.gd). Main _ready constructs menu, audio, diagnostics and study components; _show_game selects mode-specific UI, _show_menu restores navigation, _notification handles Android Back and lifecycle, _set_landscape controls orientation/scale. Most UI nodes are assembled programmatically. Free Piano has its own [scene](../../free_piano.tscn). Dragon is a [Control scene](../../dragon_adventure/adventure.tscn) instantiated from About, shares audio and overlays the same MIDI panel. Main restores orientation/content scale on exit.

```mermaid
flowchart TD
 P[project.godot] --> M[main.tscn / main.gd]
 M --> Menu[menu.gd / credits.gd]
 M --> G[Exercise controllers]
 M --> C[Circle explorer / practice]
 M --> H[Harmony Lab]
 M --> F[free_piano.tscn]
 Menu --> D[Adventure scene]
 D --> Fly[Flight]
 Fly --> R[Round + Profile]
 Fly --> S[Stage + Rig]
 Fly --> K[Staff + Keyboard]
 M --> A[PianoAudio]
 G --> A
 H --> A
 Fly --> A
```

[Settings](../../scripts/settings.gd) is a RefCounted settings model (enum choices, masks and migration). Main and MIDI bridge use it. user://settings.cfg on Android or res://.piano_settings.cfg in desktop editor. [Finish](../../scripts/finish.gd) and [WorkspaceStyle](../../scripts/workspace_style.gd) supply theme/geometry. Model functions are predominantly static or RefCounted scripts preloaded by Control controllers.

## Input and ownership

Three autoloads, in order, MidiInput, MusicalInput and InputRouter. MidiInput obtains Android plugin singleton and manages lifecycle, remembered device and source selection. MusicalInput emits a normalized MusicalEvent for touch and MIDI; Router has a single active exercise, callable, accepted event kinds, source and session/time filters. Diagnostics subscribes independently, so observes normalized events irrespective of active exercise. See [input_router.gd](../../scripts/input_router.gd): activate, arm_question, set_suspended, deactivate and _route. Filters stale timestamps, duplicate held (channel,pitch) Note On and inactive/hidden handlers.

```mermaid
flowchart LR
 BLE[Android BLE MIDI] --> Java[BluetoothMidiPlugin]
 Java --> Mi[MidiInput autoload]
 Mi --> Mu[MusicalInput autoload]
 Touch[Screen controls] --> Mu
 Mu --> R[InputRouter]
 Mu --> Diag[MIDI diagnostics]
 R --> Ex[Active exercise]
 Ex --> Policy[AnswerPolicy / domain logic]
 Ex --> Au[PianoAudio where appropriate]
```

Choice buttons call controllers directly. Key-driven modes subscribe via router. Main has exercise start/reconnect guards and can suspend routing when modal MIDI panel appears. Original MIDI exercises use global input source and pause on loss. Dragon Flight independently chooses MIDI whenever connected (_source), falls back to touch on disconnect, and controls input while God Mode panel open. Important regression boundary.

## State and recovery

- Trainers maintain target, question bag, accepted notes and feedback timers locally. Data utilities (Notes, Chords, KeyTheory and specialized generators) provide pitch and spelling. AnswerPolicy encapsulates validation predicates.
- Harmony Lab holds composition model, sequence, voicing editor and transport. HarmonyStore uses temporary writes, validation, backup, preservation of damaged files and debounced saves. HarmonyInterchange validates schema, size and MIDI range; import assigns new composition identity. Background/exit flush logic in controller; file picker errors handled in UI.
- Dragon Round tracks logical target/bag, magic, clean streak, errors and stars. Profile writes a ConfigFile on each answer before visual Stage advance. Player/God separately persisted. Backup load and temporary rename, failure reports warning. A save error is not propagated to player UI by Flight.
- Native Java asynchronous MIDI open/close state, cancellation and session tagging isolate callbacks. Main owns presentation lifecycle and shares audio. See [04](04_MIDI_AND_AUDIO.md).

## Coupling and regression risks

Main/Menu coordinate UI construction, orientation, preferences and MIDI recovery. Many controllers tie feedback drawing, answer state and audio together. Staff and keyboard variants have distinct drawing/pitch logic. Dragon reuses core staff, pitch, sound and routing but duplicates note bag and keyboard layout, references Flight/Stage internals from debug panel and tests. Main calls menu's private credits focus method. Stage name forest_stage now serves every dragon; graphical asset caches static with no explicit unload policy. Harmony Lab a distinct substantial subsystem. Review sizes in [inventory](evidence/INVENTORY.md) and coverage before extraction.

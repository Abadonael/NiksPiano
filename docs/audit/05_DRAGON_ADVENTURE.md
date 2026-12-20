# Dragon Adventure (experimental)

Purpose: approachable, calm note-reading practice for children using a watercolor dragon family, with immediate musical progression and reinforcement. Embedded in Nik's Piano, potentially extractable. [About](../../scripts/credits.gd) emits dragon_adventure_requested via [menu](../../scripts/menu.gd); [main](../../scripts/main.gd) _open_adventure instantiates [adventure.tscn](../../dragon_adventure/adventure.tscn), sets landscape, injects shared audio, and links MIDI. Back from Flight returns to selection; from selection closes and restores About orientation, scale and focus. [adventure.gd](../../dragon_adventure/adventure.gd) owns views, profile switches, debug panel and launch. Every entry begins Player.

## Six configurations

From resources via [family.gd](../../dragon_adventure/family.gd) and [level.gd](../../dragon_adventure/level.gd). Clef 0 treble, 1 bass. Each has 10 stars to unlock immediate next stage.

| Resource | Range and exact allowed MIDI | Keyboard | Gate IDs / art |
|---|---|---|---|
| [Forest](../../dragon_adventure/forest.tres) | C4–F4: 60,62,64,65 | C4–B4, four active | 0 stone |
| [Sun](../../dragon_adventure/sun.tres) | C4–B4: 60,62,64,65,67,69,71 | C4–B4 | 0 stone |
| [Flower](../../dragon_adventure/flower.tres) | C4–B4: 60,62,64,65,67,69,71 | C4–B4 | 0 stone, 1 mushroom, 2 branch |
| [Cloud](../../dragon_adventure/cloud.tres) | C5–B5: 72,74,76,77,79,81,83 | C5–B5 | 3 cloud |
| [Moon](../../dragon_adventure/moon.tres) | C4–B5: 60,62,64,65,67,69,71,72,74,76,77,79,81,83 | two octaves | 2 branch |
| [Crystal](../../dragon_adventure/crystal.tres) | C3–B3: 48,50,52,53,55,57,59 (bass) | C3–B3 | 4 crystal |

## Musical state and input

[Round](../../dragon_adventure/round.gd) RefCounted rule model. _next_note shuffles all level notes, consumes one by one and prevents immediate repeat between bags. Restored progress validates target and bag. submit ignores outside 0–127, black notes and inactive naturals within configured keypad span (e.g. Forest G4); a natural note in another octave can be WRONG. Correct answers immediately issue next target. Wrong answer retains target, magic −3 (floor 0), resets streak, marks current question unclean and increments capped consecutive errors. Correct magic +1 (cap 10); after a prior wrong answer clears unclean without credit toward next clean streak. Three consecutive first-attempt questions award one star and reset streak. No time-based magic decay. Input pointer/held MIDI suppression occurs in keyboard/router, so repeat attacks must release; rapid distinct attacks may advance new questions without waiting for animation.

Flight _submit updates profile synchronously before visual movement. Touch accepted pitches play through shared audio; MIDI attacks use instrument sound. [Flight](../../dragon_adventure/flight.gd) computes staff coverage via Notes, draws shared staff with themed shader and hides keyboard on physical connection (automatically uses connected device). On disconnect restores touch while retaining question. Debug panel can disable answering. Unlike standard modes, global source preference is overridden by actual connection state.

## Motion and state

[forest_stage.gd](../../dragon_adventure/forest_stage.gd) serves all six. Dragon x=27.5% viewport, waiting gate x=53%, gate spacing=.685 viewport width. Goal increments on accepted answer only when next gate near (<=.69); additional quick answers can share crossing. _travel capped speed .70 widths/sec, acceleration 1.65, braking 1.15, dt <=.1 and ≤1/120 substeps to stop at goal. Distant landscape shifts roughly a quarter of foreground travel. Checkmark marks solved gate. Continuous bounded scroll between waits.

[DragonRig](../../dragon_adventure/dragon_rig.gd) state enum HOVER, FLY, ANNOYED, LANDING, GROUNDED, TAKEOFF. Speed toggles hover/fly. First wrong triggers short reaction, second initiates landing; repeated wrong when landing/grounded avoids restarting. Correct during landing/grounded starts takeoff from current grounding; pose tween replacement kills old tween. Correct while annoyed clears reaction. Tween-controlled grounding moves rig toward planted position. Forest articulated shader/wing motion, other dragons whole-portrait movement.

show_magic sets three tweened float phases (1.1 s): veins power≥3, flowers≥7, pearl power=10 (leaf interval at max). Values update shader uniforms and alpha every frame. Losing 3 from 10 retains veins and flowers; effect details and test gap in [06](06_RENDERING_AND_ASSETS.md) and [08](08_KNOWN_ISSUES_AND_DEBT.md).

Stage handles reward visual delay, waits until gate passes dragon, animates up to six active star flights for .90 s to badge, combines overflow amounts and updates visible count on arrival. Logical stars/save already updated so leaving mid-animation retains reward. Unlocks stored monotonically after predecessor reaches threshold, except God Mode all available.

## Persistence and test profile

[profile.gd](../../dragon_adventure/profile.gd) stores player/god independently in user://dragon_adventure_player.cfg and dragon_adventure_god.cfg. First missing Player file and backup can migrate legacy dragon_adventure.cfg stars; God does not migrate. Per-level fields stars, magic, streak, unclean, target, bag and unlocked; selection by ID. consecutive_errors and pose/scroll/star trajectories transient. Save temp, rename current to .bak, rename temp, remove backup on success; load primary then backup; warns on failure. Review corruption/type validation and failure reporting.

Long hold profile icon (1.15 seconds) opens God Mode, all levels regardless of stars. [debug_panel.gd](../../dragon_adventure/debug_panel.gd) exposes dragon, phase, pose, test answer, gate/star behavior and confirmed reset. Profile reset only in God. Settings (MIDI/sound) and shared audio/router common. God isolation convenience, no authentication. New entry starts Player and exit restores parent menu.

Extraction would require replacing shared settings, audio, input/router, staff/notes/chords, Finish and free-key geometry dependencies plus entry/navigation; resources and round/profile logic already localized.

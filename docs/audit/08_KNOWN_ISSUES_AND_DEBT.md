# Known issues and technical debt

## Dragon Adventure 0.8.0 visual backlog

- Sun has a visible head artifact in the accepted artwork.
- Forest has occasional wing-pose cuts and held-keyframe stepping at handoffs, small paw-edge artifacts in intermediate paintings, apparent differences in paw size between airborne and grounded poses, and discrete changes to ornaments and sprigs between painted keys.
- Forest's mobile textures can look softer at larger display sizes. The [Forest mobile test report](../dragon_adventure/FOREST_MOBILE_TEST.md#known-limitations-and-stop-point) records the affected assets and transitions.

## Historical 0.7.20 audit backlog

Severity is preliminary audit triage (high = material reliability/educational effect, medium = significant UX/maintenance, low = limited effect). Evidence statuses distinguish proven source behavior, reported defects, historical records and hypotheses. No fixes undertaken.

| Issue and severity | Evidence and affected components | Impact / verification | Investigation direction |
|---|---|---|---|
| D1 Forest magic barely visible, high | User reports no visible magic on Android despite flight/landing. Rig.show_magic/update_pose, body/wing shaders and phase test | Reported, not reproduced on Android; desktop historical captures show subtle change. Numeric phase success does not prove display | Identify tested APK, reproduce 0→3→7→10 with God Mode and actual answers on target phone; check sampler/uniform/opacity, capture pixels and ensure visual legibility |
| D2 Other dragons stand while flying, medium | Rig _ready and update_pose non-Forest branch uses a standing portrait from family sheet and whole-character bob | Confirmed implementation; user report consistent | Commission separate source layers/flight poses, compare silhouettes in motion |
| D3 Cloud gate lacks contrast, medium | User report; art.gd crop gate 3 from pale blue cloud, common valley and Cloud tint | Reported, asset colors support concern; Android contrast not measured | Compare composited gate against background at intended scales/daylight; consider art/color boundary changes after audit |
| D4 pale sprite edges and feet, medium | User report; source sheet has shadows, RGB mask leaves partial alpha; existing Moon capture shows pale patch beneath feet/gate | Partial confirmation in assets and desktop capture; Android extent unverified | Compare alpha composites against contrasting solid backgrounds, assess feathering and color contamination; distinguish shadow art from debris |
| D5 shared landscapes, medium | Stage VALLEY/MEADOW and resource tints; all characters same stage | Confirmed source and reported; unfinished differentiation | Assess asset memory/per-world visual requirements |
| D6 Moon 2-octave practice, enhancement | Moon.tres and keyboard geometry; user found promising | Planned idea, not defect | Evaluate adapting two-octave geometry to core staff recognition |
| D7 uncertain APK, high | Latest local manifest v0.7.20/44; no commit metadata; latest phone build unconfirmed | Confirmed evidence limitation | Establish build provenance and verify phone version + APK hash |
| D8 phase verification blind spot, high | tests/dragon_adventure_smoke.gd: 249–254, 324–329, _capture 393–399 | Numeric magic and phases tested; screenshot save only. No rendered appearance assertions | Add parameter/texture checks and visual acceptance on Android |
| D9 profile write reliability, medium | profile.gd _write temp/backup rename, no payload/schema verification, Flight ignores save Error | Suspected risk on failures/corruption; logical profile tests pass | Test malformed types, interrupted writes, stale backup, disk error and recoverable files |
| D10 shared options/profile boundary, medium | Flight _source uses connection regardless of selected global source; shared audio and MIDI; no authentication for God | Confirmed design divergence, no bug proven | Review desired cross-module behavior, ensure debug actions can't affect Player progress |
| C1 BLE reliability, high | Android async callback lifecycle, identity-dependent reconnect, pauses disconnect | Source and synthetic tests; physical test pending | Phone/instrument matrix, permission failures, background, stale callback/port release, repeated notes |
| C2 Android audible latency, high | Historical Pixel 5 report, piano_audio and worker/frame pipeline | Reported historically; no measured Android latency | Instrument end-to-end attack/audio and compare routes and device buffers |
| C3 notation reach/spelling, medium | Notes.staff_pool core exceptions, sharp-only helper, distinct notation renderers | Confirmed scope/exception, specific misrendering not proven | Review ledger and enharmonic consistency with music teacher, extreme registers |
| C4 no USB/desktop MIDI, medium | Native filter TYPE_BLUETOOTH and plugin Android-only | Confirmed limitation | Assess transport abstraction without changing existing BLE contract |
| C5 Harmony scope and event override, medium | One linear 4/4 sequence, event-specific pattern supported in interchange/playback but editor only changes global | Confirmed limitation | Validate schema/UX and failure paths before expansion |
| C6 composition exchange Android SAF, medium | HarmonyInterchange picker and FileAccess; tests use Windows paths | Implemented, actual provider behavior pending | Exercise Downloads, cloud provider, deny/cancel/reopen/invalid JSON on device |
| C7 main/menu and separate rendering controllers, medium | Large scripts and overlapping staffs/keyboards; main direct _credits access | Source-confirmed coupling, regressions suspected | Evaluate responsibility and shared contracts against metrics |
| C8 pedagogy backlog, low | Roadmap issues #1/#2, prior state; reference-note drills, grand staff, rhythm assessment, analytics absent | Planned/unimplemented; intended scope needs confirmation | Ask curriculum owner for prioritization |
| C9 resource lifetime and performance, medium | Static Dragon image caches, per-pixel runtime crop, sample preloads and voice pools; WAV exit warnings | Source risks and exit warnings observed; no runtime benchmark | Profile Android memory, UI jank, scene transitions, repeated entries and audio lifetime |
| C10 build/release reproducibility, high | Ignored template/AAR/APK, manually installed tools, no CI, APK provenance missing | Source can be inspected and plugin rebuilt; new APK intentionally not generated | Establish reproducible export and artifact hash, without publishing keys |
| C11 asset provenance, medium | Licensed piano and font notices; historical generated/approved Dragon art without a separate rights manifest | Historical origin documented, formal rights verification incomplete | Confirm redistribution rights and ownership of art before broader distribution |
| C12 privacy, medium | Settings includes last Bluetooth identity/name, local compositions; permissions and no Internet export | Source inspection, no runtime privacy audit | Review retention/deletion/local backup and privacy on children’s devices |

## Why magic-phase test results and observations can coexist

Tests use Round magic values, assert rig.veins/flowers/pearl values after 1.16 seconds, and verify stars arrived and speed stopped. Capture helper waits for frame_post_draw and checks save_png return code. This proves an image file encoded in a windowed run. It does not inspect sprite.visible, modulate alpha, shader texture assignments/uniforms, animated frames, pixel output or perceptual visibility. Shader setup and per-frame updates exist in production ([rendering](06_RENDERING_AND_ASSETS.md)). The image can be fully valid yet effect nearly invisible. Report consistent with subtle overlays; exact issue remains open pending device and build identification.

No TODO/FIXME/HACK/XXX strings found in scanned production GDScript/Java and tests by audit grep. This is not a measure of debt. Historical documentation lists deferred scope. For independent review, look beyond these issues and report reproducible findings, including risks in normal core musical modes.

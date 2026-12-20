# Forest Animation Lab — inspection and review report

## Scope and reproducibility

This is a desktop art-only candidate based on the published Nik's Piano 0.7.20 audit snapshot `2038b4fe4ce5665dfece77d5483fb7580cceb715`. It is additive to the existing Godot project. No production rig, scene, textures, musical exercises, audio, scoring, progression, persistence, other dragons or Android configuration are changed. The development directory contains a .gdignore so normal project scanning and resource export do not discover it; it is run directly by scene path. The app's existing project autoloads still start when Godot runs the scene, but the lab does not instantiate the game scenes or use the input or profile services. No main scene, Dragon Adventure or player/God Mode progress is opened.

## Launch

Use the existing project root (the directory with project.godot). If this is a fresh checkout, import the normal project assets first with the project's desktop Godot version. The lab scene is deliberately hidden from normal editor scanning, so run its explicit path from a shell:

```sh
godot --path . --rendering-method gl_compatibility --resolution 1280x800 res://dev/forest_animation_lab/lab.tscn
```

On Windows use PowerShell and the actual path to the existing Godot executable (or `godot` if it is in PATH). This is not a new project or an APK. Godot 4.7 is the project's declared version; this review environment provided 4.8, so repeat the visual review with your installed version.

### Controls

- Hover and Flight: motion at constant location, flight has a slight forward lean (candidate).
- Annoyed: brief existing blink/reaction and restrained body motion; replay without looping to view a single reaction.
- Landing, Grounded, Takeoff: **diagnostic approximations only**, not anatomically finished.
- Sequence: 11.6 seconds, hover → flight → annoyed → landing → grounded → takeoff → flight/hover. It is an art timing proposal, not production event timing.
- Magic: slider 0–10; shortcuts 0, 3, 7, 10. When playing, the magic layers ease over 1.1 seconds; paused, a requested value is shown immediately for comparison. No score or game state.
- Original/Candidate: same source texture and rig; candidate changes instance-only materials and candidate pose parameters. Original uses original materials but shares the lab's deterministic timeline.
- Game landscape uses the existing valley, meadow and gate textures at representative 960×248 gameplay-region scale; no scrolling. Light and dark show silhouette and edges. Enlarged is an inspection view, not a gameplay size. The approved ground-reference button opens the original concept sheet.
- Play/Pause, timeline scrub, ±1 frame (1/60 s), 0.25×/0.5×/1×, loop, restart. Magic state is controlled independently of the timeline.

## Source and rig inspection

The approved source is `docs/dragon_adventure/references/03_forest_dragon_magic_and_poses.png`. The current production body, cut wing, face/blink patch, flower/vein overlays, leaf and pearl are available via `dragon_adventure/dragon_rig.gd`; existing texture masks retain the watercolor identity. The rig uses the same wing texture for near/far wings, with shader deformation of parts of the source painting. Its original body was extracted from a flying, nose-up composition, with tucked feet and occluded neck/wing/leg anatomy. Moving the flying body down to a line does not create planted feet or believable load-bearing joints. The dark diagnostic capture still exposes a pale seam/remnant at the wing and neck and other imperfect cut edges; the prototype intentionally does not paint or distort away lost anatomy. An isolated detached wing-alpha component (~125 pixels at x170–188, y30–63 in the source mask) is suppressed in the candidate shader; this is a limited cleanup, not certification of the entire silhouette.

Reusable now: original body painting, flying silhouette subject to review, wing art, face/blink, painted botanic strokes, separate drifting leaf, pearl, background. The original ground pose is a valuable **reference**, not clean aligned layered production art.

## Why magic was hard to see

In the existing `round.gd` correct answers increase power by 1, mistakes reduce it by 3. `flight.gd` requests the rig's magic state from the updated power. `dragon_rig.gd` eases the phase components over 1.1 seconds, with veins at component × 0.82, flowers layered through their source alpha, pearl at 0.29 and a small periodic leaf. The thresholds are 3, 7, 10. So magic wiring exists. But painted vein pixels have low source alpha: 1,871 nonzero pixels at mean alpha ~56/255 (22%), only six exceed 200/255. The flower overlay has 1,198 nonzero pixels, mean ~90/255. These traces occupy a small fraction of the body's/wing's visible pixels and become subtler at gameplay scale. Existing scalar checks alone cannot prove visibility. This offers a directly reproduced desktop explanation; the exact cause of the reported physical-phone symptom has not been independently reproduced on Android.

Candidate shaders make the existing actual veins and flower strokes clearer and slightly broader, and add restrained highlights to the existing botanical ornamentation rather than flashing the entire sprite. Phase 10 adds a second slow drifting leaf and modest pearl reinforcement. No new replacement illustration, particles shower, flashing, fast camera movement or new source texture edits. Phase colors, shapes and animation timing remain proposals for human review.

### Matched-capture evidence

Enlarged, identical light backgrounds, identical hover pose at t=0.70 s. Counts below are pixels whose largest absolute RGB channel change is ≥30 relative to phase 0, at the same clock in each version. Values are screenshot measurements, **not** a perceptual/Android visibility metric.

| Power | Original | Candidate | Candidate game scale |
| --- | ---: | ---: | ---: |
| 3 | 221 | 1,885 | 487 |
| 7 | 850 | 3,024 | 782 |
| 10 | 1,193 | 4,084 | 1,136 |

## Required new source art — next Art Gate

Do not replace Forest with a redesigned dragon. Match the approved green Forest exactly: sage/olive watercolor palette, warm cream belly, eyes, flower/leaf head ornament, tail leaves and wing shape; facing right, consistent proportions and lighting. Keep the existing approved art untouched.

1. Clean **grounded key pose** with all four feet bearing weight on one clearly marked baseline, natural elbows/knees, lowered body and folded wings. Paint complete body, near/far legs and folded wings, including areas normally hidden under wings or other limbs.
2. Clean **horizontal flying key pose**, sustained airborne profile/three-quarter view compatible with the approved angle, tucked but correctly articulated legs, natural neck, independent wings. Supply neutral/up/down wing references with intact membranes; include landing contact and takeoff push-off keyframes at the same angle and scale.
3. Layer export: torso, neck/head, tail, near/far front and rear legs, near/far wings; full coverage under overlaps and about 15–25 px overlap around joint pivots at a 1024 px body scale. Existing leaf/flower motifs, closed eyes/blink, subtle annoyed eye/mouth expression as separately aligned layers. Wings should have dedicated unfolded and folded silhouettes. Magic botanical layers: wing veins, torso/tail botanical strokes, warm flowers, subtle leaves; no baked broad glow.
4. Transparent RGBA PNG, full consistent canvas/registration, high-resolution (~1024 px dragon bounding dimension), consistent pivots and ground-line guide; no white paper, background, baked cast shadow, text or outline halo. Preserve watercolor edge softness, avoid opaque fringe. Provide combined reference PNGs and separate layers. Confirm the new key poses as artwork before rigging.

Until these inputs are approved and available, grounded, landing, takeoff and ground-related transitions stay **Blocked**. More deformation is not a substitute for missing pixels or anatomical art.

## Review evidence and verification

- Visual pack: direct Godot captures at enlarged/light, enlarged/dark and representative gameplay scale, including matched original and candidate magic phases; complete GUI screenshot. 232 Godot frames at 20 fps form the 11.6-second sequence clip. The video animates phase rise for review only, not a score or reward behavior.
- Headless smoke: 41 assertions/checks for pose sampling, finite positions, thresholds 0–10, landing/takeoff endpoints, candidate switching, backgrounds and eased magic. Run:
```sh
godot --headless --path . res://dev/forest_animation_lab/lab.tscn -- --smoke
```
- Deterministic capture (windowed driver required, outputs PNGs and optional video frames):
```sh
godot --path . --rendering-method gl_compatibility --resolution 1280x800 res://dev/forest_animation_lab/lab.tscn -- --capture-dir=/absolute/output/path --video-frames
```
- Windowed render executed in Linux under Godot 4.8 GL Compatibility/software OpenGL, with successful capture; reported driver V-Sync not supported. No Android APK built, no physical MIDI test, no production gameplay regression run; these are not necessary for this additive art preview and not asserted as passed.
- Review-ready: hover, flight, annoyed, four magic phases and their easing (all pending artistic review). Ground-related clips are visible diagnostics only. Review each gate in the [persistent acceptance checklist](forest_art_acceptance.md). **No artistic approval, gameplay integration, or production replacement is implied by these checks.**
- Independent smoke run with a fresh XDG_DATA_HOME produced no files in that user-data directory. All 361 files in the original source archive were verified byte-for-byte identical after reverting automatic Godot 4.8 import-metadata refreshes; only the new lab directory and two documentation files are intended for the review branch.

# Questions for the independent auditor

Please evaluate implementation baseline and current package independently. Prioritize user impact, probability, scope of regressions and cost of remediation. For each finding cite commit/path, function or code line, reproduction steps or concrete evidence, verification method, and an actionable direction. Identify uncertainties and issues overlooked by the developer.

## Whole application

1. Are main/menu controllers and subsystem boundaries proportionate to project size? Where do responsibilities overlap or create fragile dependencies?
2. Which domain rules, keyboards and staff renderers should share contracts, and which legitimately differ? Could consolidation cause musical or visual regressions?
3. Is notation correct (clef, octave, accidental, enharmonic spelling, ledger, inversion, interval quality, major/minor scale), including edge ranges? Are pitch-class vs exact-pitch rules pedagogically appropriate?
4. Is generation sufficiently varied and fair? What feedback, anti-spam, simultaneous input and retry cases are incorrect?
5. Does normalized input and Android session management correctly handle duplicate events, late callbacks, release/hold, lost permission, multiple channels, device reconnect and lifecycle? Are there native concurrency/leak risks?
6. What are likely latency bottlenecks and what instrumented tests would establish BLE and audible latency? Are voice pools, sample tuning, gain and fades appropriate?
7. Are settings and compositions robust to malformed data, interruptions, storage provider errors and migration? Is Android lifecycle consistent across navigation and audio?
8. Are resource sizes, lifetimes, memory and CPU/GPU usage appropriate for lower-powered Android devices? What measurements should guide optimization?
9. Are security and privacy appropriate for an offline child-oriented app, including permission scope, locally saved device identifiers, imported JSON, debug access, third-party notices and signing?
10. Can an independent developer build with prescribed toolchain? What dependencies, provenance, documentation or CI evidence are missing?
11. Which suites test actual behavior versus internals? What regressions are likely to escape current tests? Distinguish desktop window, synthetic MIDI and physical Android.
12. Which application-level changes provide highest value given learning goals and actual project size?

## Dragon Adventure

13. Are logical question progression, world scroll, state machine, landing/takeoff, repeated attacks, reward and speed constraints correctly separated? Are corner cases reproducible?
14. Why might Forest phase values pass while magic appears absent on Android? Inspect shader/texture/alpha and animation paths, use reproducible rendered comparisons on device.
15. Do non-Forest character poses, gate contrast and cutout remnant artifacts require different source art or rendering pipeline? How should quality be evaluated?
16. Is separate Player/God persistence correctly isolated through errors, resets, migration and rapid navigation? Where could shared global MIDI/audio settings surprise users?
17. Is implementation appropriate for experimental scope? How feasible is standalone extraction, and which shared dependencies need stable interfaces?
18. What defects, opportunities or risks beyond the published inventory should be investigated? Distinguish findings confirmed by code/reproduction from proposals. Recommend the smallest effective interventions and acceptance criteria.

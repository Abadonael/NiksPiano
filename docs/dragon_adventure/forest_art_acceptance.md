# Forest — art acceptance gates

**Status: REVIEW ONLY. No artistic gate has been approved.**
Base: NiksPiano 0.7.20, audit snapshot `2038b4fe4ce5665dfece77d5483fb7580cceb715`.
Development-only scene: `res://dev/forest_animation_lab/lab.tscn`.
Review evidence: Forest Art Review screenshot pack and sequence preview; see [art report](forest_art_report.md).

Status legend: **Pending** = candidate ready to inspect, not approved; **Blocked** = reviewable diagnostic approximation, not ready for artistic sign-off without new art. Never mark a checkbox or change a status to Approved without explicit user confirmation of that specific gate. Automated checks cannot grant artistic acceptance.

| Gate | Review target | Evidence / how to inspect | Status |
| --- | --- | --- | --- |
| P01 | Approved visual identity, proportions, palette | Candidate hover vs approved concept | Pending |
| P02 | Hover pose | Hover, 0 power, light/dark | Pending |
| P03 | Forward flight pose | candidate_flight.png, dark alternative | Pending |
| P04 | Annoyed pose | candidate_annoyed.png; half speed | Pending |
| P05 | Grounded pose, feet visibly supporting weight | candidate_grounded.png / dark | Blocked: tucked flying limbs |
| P06 | Wing fold, neck and torso occlusion on ground | Dark background, enlarged | Blocked: missing hidden source pixels / seams |
| A01 | Hover loop, breathing / wings / blink | Hover, loop, 1× and 0.25× | Pending |
| A02 | Forward flight cycle | Flight, loop, game scale | Pending |
| A03 | Annoyed reaction, mild and brief | Annoyed, replay without loop | Pending |
| A04 | Landing animation and contact | Landing, frame-step | Blocked: no planted leg art |
| A05 | Grounded idle | Grounded, loop | Blocked: no planted leg art |
| A06 | Takeoff motion | Takeoff, frame-step | Blocked: no ground-to-air anatomical poses |
| M01 | Plain (0–2) | candidate_phase_00.png | Pending |
| M02 | Veins (3–6) | candidate_phase_03.png | Pending |
| M03 | Bloom (7–9) | candidate_phase_07.png | Pending |
| M04 | Harmony (10) | candidate_phase_10.png | Pending |
| M05 | Gentle magic fade and recovery | Change 0→10→0 at 1×, no flash | Pending |
| M06 | Botanical details readable at gameplay scale | game_scale_phase_00/03/07/10.png | Pending |
| T01 | Hover → flight | Sequence, 1× | Pending |
| T02 | Flight → annoyed → hover | Sequence; individual Annoyed ends neutral | Pending |
| T03 | Hover → landing | Sequence, 0.5× | Blocked: landing art |
| T04 | Landing → grounded | Sequence, frame-step | Blocked: contact and wing fold |
| T05 | Grounded → takeoff | Sequence, frame-step | Blocked: ground art |
| T06 | Takeoff → flight/hover | Sequence, frame-step | Blocked: source poses |
| Q01 | Alpha edges, light and dark backgrounds | candidate_flight_dark.png / grounded_dark | Pending for flight; ground Q02 |
| Q02 | No visible ground-pose seams or paper remnants | Enlarged dark-background grounded pose | Blocked |
| Q03 | Calm, non-flashy, no distracting motion | Game-scale playback and child/parent review | Pending |

## Approval log

- [ ] User explicitly approves selected flight/hover poses and individual loops.
- [ ] User explicitly approves annoyed reaction.
- [ ] User explicitly approves each magic phase and their transitions at gameplay scale.
- [ ] User approves new source art when available, grounded pose, landing, grounded idle and takeoff.
- [ ] User explicitly approves each complete transition and final alpha quality.
- [ ] User explicitly authorizes a later gameplay integration task.

Record date, gate IDs, exact candidate revision and user's feedback for each decision. No gameplay integration belongs to this branch or this review stage.

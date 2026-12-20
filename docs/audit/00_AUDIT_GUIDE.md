# Independent technical audit guide

Prepared 20 December 2026 for external review of Nik's Piano, an offline music trainer, piano and editor with an experimental child-oriented game. Audit musical correctness, maintainability, reliability, rendering quality, reproducibility and technical debt across the entire application.

## Source identity

Implementation baseline [daffb446624d39e3b216df5d166ac590e87edc88](https://github.com/Abadonael/NiksPiano/commit/daffb446624d39e3b216df5d166ac590e87edc88) captures the existing 0.7.20 working tree. This package follows it on [audit/0.7.20](https://github.com/Abadonael/NiksPiano/tree/audit/0.7.20). Original local/remote codex/v0.7.18-rc.2 both pointed to 7afa88d8b00ed21c6a96f8e653b80dfdfaaa0bd7. Remote main was 50dbb8a774431500f21fb443be753e0337772e3a (local main two commits behind). Six modified tracked files and 79 untracked files constituted the pre-existing 0.7.20 integration, resources, tests and history. No application behavior was edited during audit preparation. See [inventory](evidence/INVENTORY.md). No AGENTS.md was found in the repository or its parents.

Version 0.7.20, Android code 44, package com.abadonael.nikspiano. The latest local APK manifest and v2 signature verify; no commit provenance establishes exact source identity or the build installed in the user's latest test.

## Reading order

1. [Current state](01_CURRENT_STATE.md), [architecture](02_ARCHITECTURE.md).
2. [Music engine](03_MUSIC_ENGINE.md), [MIDI and audio](04_MIDI_AND_AUDIO.md).
3. [Dragon Adventure](05_DRAGON_ADVENTURE.md), [rendering/resources](06_RENDERING_AND_ASSETS.md).
4. [Testing/build](07_TESTING_AND_BUILD.md), [known issues](08_KNOWN_ISSUES_AND_DEBT.md).
5. [Source map](09_SOURCE_CODE_MAP.md), [audit questions](10_AUDIT_QUESTIONS.md).
6. [Inventory](evidence/INVENTORY.md), [validation evidence](evidence/VALIDATION.md), [asset evidence](evidence/ASSETS.md).

Historical material: [0.7.18 RC2 state](../CURRENT_STATE.md), [pilot](../dragon_adventure/PILOT.md), [iteration 2](../dragon_adventure/ITERATION_2.md), [Workspace design](../../design-reference/WORKSPACE_IMPLEMENTATION_REFERENCE.md) and [carbon studies](../../design_refs/README.md). Some are in Russian and record earlier decisions; verify against current source. Source links are relative to the audit checkout.

## Reproduce and interpret evidence

Clone audit/0.7.20, open project.godot in Godot 4.7.2, import resources and follow [07](07_TESTING_AND_BUILD.md). The native Android library is rebuilt using the installed matching Android template. Windows allows mouse/touch simulation and synthetic MIDI. Device-level Android and Bluetooth tests must be conducted separately. No fresh APK was made.

**Implemented** means source inspection supports it; **automated** means an existing test exercised the specified behavior; **historical** means a prior record; **reported** means user observation; **manual desktop** means visual examination of a desktop capture; **unverified** means evidence is insufficient. Highest priority includes Android MIDI lifecycle/latency, visible magic phases, alpha extraction, state/persistence, musical correctness and coverage blind spots.

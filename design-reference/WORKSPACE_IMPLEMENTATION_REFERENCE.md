# Nik's Piano — Workspace (Concept C) Implementation Reference

Historical reference for the Workspace redesign. For the current implementation and remaining work, see the [0.7.18 technical snapshot](../docs/CURRENT_STATE.md).

## Authority and scope
- `NiksPiano_Menu_Design_Lab.html` is the actual interactive comparison artifact. **Only Concept C (`C · Workspace`) is selected**. A and B are rejected and must not influence the implementation.
- `NiksPiano_Workspace.png` is a screenshot of the concept, which includes an outer design-lab interface. **Only the phone screen in the center** is the application's visual reference. Nothing from the surrounding comparison interface belongs in the application.
- This is a *navigation/menu restyle only*, not a change of game modes, music, playback, learning algorithms, existing Circle of Fifths screen, or Harmony Lab screen.
- Final displayed product name: **Nik's Piano** (with apostrophe). Keep technical identifiers and Android package unchanged.

## Remove completely
- `PERSONAL MUSIC STUDIO`, `07 / МОДУЛЕЙ`, `NO ADS · OFFLINE · PLAY AT YOUR PACE`, any marketing slogans, `Ваша музыкальная практика`, `Музыка. В вашем темпе.`, decorative modules counts, screen design-study labels, and `СВОБОДНО`.
- Do not add gratuitous badges, numbering, progress counters or filler explanatory text.
- No language flag or language selector yet. Preserve current Russian strings and settings. Localization will be handled before release.

## Keep from Concept C
- Deep blue-black graphite base (`#0c151b`, darker lower gradient `#071218`), subtle static tonal layering rather than a video, animated background or shader.
- Matte structured dark surfaces `#17242a` / `#15262d`, delicate separators `#2c454b`.
- Readable soft ivory/cool pale text `#e4f4f2`, muted metadata `#93aab3`.
- Restrained muted teal interaction color `#267d81`, premium but NOT neon glow or saturated fluorescent lines.
- Square-ish rounded corners (~8–12 logical pixels in the HTML reference, scale appropriately in Godot); composed 2-column training tiles; full-width theory & instruments rows; strong negative space and touch targets.
- Compact top bar: `Nik's Piano`, info, sound. Visual hierarchy designed for 320-wide and S23-like Android screens.
- Main navigation groups, plain labels `Практика`, `Теория и творчество`, `Инструменты` (no 01/02/03 or `ОСНОВЫ/СИСТЕМЫ/СВОБОДНО`).
- Real mode shortcuts: `По нотному стану`, `По названию`, `Аккорды`, `Мелодии` as 2x2 tiles; `Квинтовый круг` and `Гармоническая лаборатория` as wide rows; `Свободная клавиатура` as a wide row. Keep existing Russian terminology when routing to game modes.
- Optional compact `Последняя практика / Продолжить` shortcut ONLY if actual locally stored prior training state exists and can be reliably rerun. If not available, omit it. No synthetic static `Мелодии` user activity.
- Selecting a training mode opens a separate settings screen; direct-use modes go directly to the already-existing screen. Real back-navigation.
- `Мелодии` options: `Арпеджио`, `Музыкальные фразы`, `Гармонические интервалы`; existing difficulty, note count, treble/bass clef options. Respect exact existing conditional visibility and local persistence. Clean grouped controls with one primary `Начать` action.
- Note-training modes must preserve existing octave range selection, presets, and relevant options.
- Light press feedback and short UI transitions (<~200ms), no heavy blur/shadow/shader/particle/background animation; launch action must not wait for animation.

## Important implementation cautions
- Reference HTML is a *design prototype*, NOT app-ready HTML and NOT permission to create a WebView. Implement native Godot Controls/theme/resources.
- Prototype includes placeholder circle/piano/lab screens; do NOT implement those placeholders. Route to the existing real screens.
- Keep the musical interactions, audio samples and audio engine unchanged; a separate Pixel 5 latency diagnosis is ongoing.
- Preserve every existing setting, configuration, user composition, saved view, and prior selection. Avoid resetting stored preferences.
- Back button, Android physical/system Back gesture, screen orientation, touch behavior, and safe area handling must be verified.
- No hardcoded S23 hardware checks.
- Keep local root and existing signing identity, version code monotonic.
- Non-programming friends should be able to open the app and navigate without interpreting technical settings screens.

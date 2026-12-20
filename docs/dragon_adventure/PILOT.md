# Dragon Adventure Pilot 0.1

Откройте **ⓘ → Dragon Adventure**. В режиме Forest Dragon ребёнок читает C4, D4, E4 и F4 в скрипичном ключе и проводит дракона через каменную арку. Три задания подряд с первой попытки дают звезду. Звёзды сохраняются по идентификатору дракона в `user://dragon_adventure.cfg`. Магическая сила, текущая нота и незавершённая серия относятся к игровому сеансу.

Кнопка MIDI открывает общую панель подключения. Подключённое пианино сразу используется в игре. Его Note On проходит через общий маршрутизатор; Note Off, в том числе Note On с нулевой скоростью, освобождает удерживаемую клавишу. Приложение озвучивает экранные нажатия с учётом общего переключателя звука. При игре по MIDI звук воспроизводит инструмент.

## Графика

Игровые текстуры лежат в [dragon_adventure/art](../../dragon_adventure/art). Компоновка следует [концепту экрана](references/01_screen_concept.png). Временный спрайт дракона вырезан по альфа-маске из полётной позы на [листе 03](references/03_forest_dragon_magic_and_poses.png), с сохранением цветка, силуэта и палитры [одобренного дизайна](references/05_approved_forest_dragon.webp). Именно полётная поза дала исходник нужного размера. Крыло поворачивается отдельно от тела. Моргание, прожилки, цветы, перламутровый ореол и лист выполнены отдельными текстурами. Каменная арка вырезана из [листа 04](references/04_obstacles_and_animation.png), с прозрачным проёмом.

Панорама `valley.webp` сгенерирована встроенным ImageGen по листам 01 и 04. Из неё выделен ближний луг `meadow.webp` для лёгкого параллакса во время перелёта. Нотный стан рисует общий рендерер с палитрой на светлой бумаге, а клавиатура строится программно по геометрии фортепиано.

<details>
<summary>Промпт пейзажа</summary>

> Create one NEW panoramic watercolor landscape background asset for the top playfield of a calm preschool game. Both provided images are visual references only: first reference's upper landscape is the composition and palette, second reference's small stone-arch scenes are the environment paint style. Render JUST the empty environment. Full-bleed wide panoramic landscape, preferably 3:1 width to height or widest possible. Low undulating sage meadow with tiny cream and dusty pink flowers decorating the very bottom corners, softly layered muted blue and sage foothills, a narrow winding blue creek in the middle distance, blue-lavender mountain peaks and a few soft warm clouds. Airy sky in upper third. Mostly flat foreground along the lower 20 percent so future sprite feet can be staged at the foreground hill line. Rear layers fade in aerial perspective, high quality soft hand-painted watercolor and warm matte paper grain that matches the cited concepts. Calm daylight, pale natural sage, dusty blue and warm cream, no oversaturation. Keep the left and right center open to stage sprites later. No character, no dragon, no arch, no gate, no obstacle, no standalone foreground tree, no focal object, no game UI, no lettering, no icons, no framing or inset panels. One continuous landscape for independent layering.

</details>

## Проверки

Запустите `tools/run-tests.ps1 -Godot <путь к Godot> -Test dragon_adventure_smoke`. Для проверки графики используйте `--resolution 360x732 --script tests/dragon_adventure_smoke.gd` без флага `--headless`. Режимы с клавиатурой и MIDI сохраняются в `builds/screenshots/0.7.19-dragon-adventure/`.

Прошли все 16 наборов Godot в режиме headless и 15 модульных тестов Android MIDI. Графические прогоны пилота, Workspace, MIDI UI и общего smoke-теста прошли в окне 360 × 732. В пилоте проверены 78 условий с графикой и 76 в режиме headless. Подключение, отключение, удержание клавиш и устаревшие MIDI-события проверены синтетическими сообщениями через действующий маршрутизатор.

Debug APK собран для `arm64-v8a`. `aapt` подтвердил `com.abadonael.nikspiano`, `versionName 0.7.19` и `versionCode 43`. Подпись APK Scheme v2 и Android-разрешения сверены с 0.7.18 RC2. Samsung S23 и физическое MIDI-пианино были недоступны. Локальный Android-эмулятор не запустился из-за аппаратного ускорения.

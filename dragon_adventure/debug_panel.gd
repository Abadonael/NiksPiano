extends PanelContainer

signal dragon_requested(index: int)
signal exit_requested
signal close_requested
signal reset_requested

const Family := preload("res://dragon_adventure/family.gd")
const Finish := preload("res://scripts/finish.gd")
const Flight := preload("res://dragon_adventure/flight.gd")
const INK := Color("#4b5445")

var flight: Flight
var _slider: HSlider
var _magic_count: Label


func _ready() -> void:
	theme = menu_theme()
	var shell := Finish.flat(Color("#fbf1e0f6"), Color("#b6ab8e"), 17, 2)
	shell.set_content_margin_all(15)
	add_theme_stylebox_override("panel", shell)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	add_child(rows)
	var header := _row(rows)
	var choose := OptionButton.new()
	choose.size_flags_horizontal = SIZE_EXPAND_FILL
	for index in Family.RELEASED:
		choose.add_item(Family.LEVELS[index].title,index)
	choose.select(choose.get_item_index(flight.dragon_index))
	choose.item_selected.connect(func(index: int) -> void: dragon_requested.emit(choose.get_item_id(index)))
	header.add_child(choose)
	_action(header, "Готово", func() -> void: close_requested.emit())

	var magic_controls := _row(rows)
	var label := Label.new()
	label.text = "Магия"
	magic_controls.add_child(label)
	_slider = HSlider.new()
	_slider.max_value = 10
	_slider.step = 1
	_slider.size_flags_horizontal = SIZE_EXPAND_FILL
	_slider.custom_minimum_size = Vector2(150, 42)
	_slider.set_value_no_signal(flight._round.magic)
	_slider.value_changed.connect(func(value: float) -> void: flight.set_test_magic(roundi(value)))
	magic_controls.add_child(_slider)
	_magic_count = Label.new()
	_magic_count.custom_minimum_size.x = 28
	magic_controls.add_child(_magic_count)

	var phases := _row(rows)
	for phase: int in [0, 3, 7, 10]:
		_action(phases, str(phase), flight.set_test_magic.bind(phase))

	var poses := _row(rows)
	_action(poses, "Мимика", flight._stage.rig.annoy)
	_action(poses, "Посадка", flight._stage.rig.land)
	_action(poses, "Отдых", flight._stage.rig.rest)
	_action(poses, "Взлёт", flight._stage.rig.takeoff)

	var attempts := _row(rows)
	_action(attempts, "Верно", func() -> void: flight._submit(flight._round.target))
	_action(attempts, "Ошибка", func() -> void: flight._submit(flight._round.target + 24))
	_action(attempts, "Ворота", func() -> void:
		flight._stage.rig.correct()
		flight._stage.advance())
	_action(attempts, "★", flight.test_star)

	var resets := _row(rows)
	_action(resets, "Сброс ★", flight.reset_test_stars)
	_action(resets, "Сброс профиля", func() -> void: reset_requested.emit())
	_action(resets, "Player", func() -> void: exit_requested.emit())


func _process(_delta: float) -> void:
	_slider.set_value_no_signal(flight._round.magic)
	_magic_count.text = str(flight._round.magic)


func _row(parent: VBoxContainer) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	return row


func _action(parent: HBoxContainer, title: String, action: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.pressed.connect(action)
	button.custom_minimum_size.y = 42
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(button)


static func menu_theme() -> Theme:
	var skin := Theme.new()
	skin.default_font_size = 21
	for type in ["Button", "OptionButton"]:
		for state in ["normal", "focus", "hover", "pressed"]:
			var panel := Finish.flat(Color("#f6ecd9") if state == "normal" else Color("#ece3cc"),
				Color("#a99e7f"), 10, 1)
			panel.set_content_margin_all(7)
			skin.set_stylebox(state, type, panel)
			skin.set_color("font_color" if state == "normal" else "font_" + state + "_color", type, INK)
	skin.set_color("font_color", "Label", INK)
	return skin

extends Control

signal closed
signal midi_requested

const Audio := preload("res://scripts/piano_audio.gd")
const Family := preload("res://dragon_adventure/family.gd")
const Profile := preload("res://dragon_adventure/profile.gd")
const Flight := preload("res://dragon_adventure/flight.gd")
const StageButton := preload("res://dragon_adventure/stage_button.gd")
const Card := preload("res://dragon_adventure/dragon_card.gd")
const DebugPanel := preload("res://dragon_adventure/debug_panel.gd")
const Finish := preload("res://scripts/finish.gd")
const VALLEY := preload("res://dragon_adventure/art/valley.webp")

@export var progress_directory := "user://"

var audio: Audio
var _profile: Profile
var _flight: Flight
var _selection: Control
var _cards: Array[Card] = []
var _back: StageButton
var _profile_icon: StageButton
var _hold: Timer
var _player_button: Button
var _debug_button: Button
var _debug: DebugPanel
var _confirmation: ConfirmationDialog


func _ready() -> void:
	_selection = Control.new()
	_selection.name = "DragonSelection"
	add_child(_selection)
	_selection.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_selection.draw.connect(_draw_selection)
	_back = StageButton.new()
	_back.pressed.connect(handle_back)
	_selection.add_child(_back)
	_profile_icon = StageButton.new()
	_profile_icon.symbol = StageButton.Icon.PROFILE
	_profile_icon.button_down.connect(func() -> void: _hold.start())
	_profile_icon.button_up.connect(func() -> void: _hold.stop())
	_profile_icon.mouse_exited.connect(func() -> void: _hold.stop())
	_selection.add_child(_profile_icon)
	var title := Label.new()
	title.text = "Dragon Adventure"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.mouse_filter = MOUSE_FILTER_IGNORE
	title.add_theme_color_override("font_color", Color("#4b5445"))
	title.add_theme_font_size_override("font_size", 32)
	title.name = "Title"
	_selection.add_child(title)

	_hold = Timer.new()
	_hold.one_shot = true
	_hold.wait_time = 1.15
	_hold.timeout.connect(_activate_god_mode)
	add_child(_hold)
	_player_button = _make_menu_button("God Mode  ·  Player", _return_to_player)
	_player_button.accessibility_name = "God Mode. Вернуться в Player"
	_selection.add_child(_player_button)
	_debug_button = _make_menu_button("God Mode", _toggle_debug)
	add_child(_debug_button)
	_confirmation = ConfirmationDialog.new()
	_confirmation.title = "God Mode"
	_confirmation.dialog_text = "Сбросить весь прогресс God Mode?"
	_confirmation.ok_button_text = "Сбросить"
	_confirmation.cancel_button_text = "Отмена"
	_confirmation.theme = DebugPanel.menu_theme()
	_confirmation.confirmed.connect(_reset_god_mode)
	add_child(_confirmation)
	resized.connect(_layout)
	_return_to_player()


func leave() -> void:
	_hold.stop()
	_stop_flight()
	hide()


func handle_back() -> void:
	if _confirmation.visible:
		_confirmation.hide()
	elif _debug != null:
		_close_debug()
	elif _flight != null:
		_show_selection()
	else:
		closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		handle_back()


func _activate_god_mode() -> void:
	if _flight == null and not _profile.god_mode:
		_profile = Profile.new(progress_directory, true)
		_show_selection()


func _return_to_player() -> void:
	_profile = Profile.new(progress_directory, false)
	_show_selection()


func _reset_god_mode() -> void:
	if _profile.god_mode:
		_profile.reset_test_progress()
		_show_selection()


func _show_selection() -> void:
	_stop_flight()
	_hold.stop()
	_selection.show()
	_profile_icon.visible = not _profile.god_mode
	_player_button.visible = _profile.god_mode
	for old_card in _cards:
		_selection.remove_child(old_card)
		old_card.queue_free()
	_cards.clear()
	for index in Family.LEVELS.size():
		var card := Card.new()
		card.name = Family.LEVELS[index].title
		card.level = Family.LEVELS[index]
		card.dragon_index = index
		card.stars = _profile.stars(index)
		card.disabled = not _profile.is_available(index)
		card.selected = index == _profile.selected()
		card.pressed.connect(_launch.bind(index))
		_selection.add_child(card)
		_cards.append(card)
	_layout()


func _launch(index: int, open_tools := false) -> void:
	if not _profile.is_available(index):
		return
	_stop_flight()
	_hold.stop()
	_selection.hide()
	_profile.select_dragon(index)
	_flight = Flight.new()
	_flight.name = "DragonFlight"
	_flight.level = Family.LEVELS[index]
	_flight.profile = _profile
	_flight.dragon_index = index
	_flight.audio = audio
	_flight.back_requested.connect(handle_back)
	_flight.midi_requested.connect(func() -> void: midi_requested.emit())
	add_child(_flight)
	_flight.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_debug_button.visible = _profile.god_mode
	move_child(_debug_button, -1)
	if open_tools:
		_toggle_debug()
	_layout()


func _stop_flight() -> void:
	_close_debug()
	_debug_button.hide()
	if _flight != null:
		_flight.leave()
		remove_child(_flight)
		_flight.queue_free()
		_flight = null


func _toggle_debug() -> void:
	if _flight == null or not _profile.god_mode:
		return
	if _debug != null:
		_close_debug()
		return
	_flight.set_answer_input(false)
	_debug = DebugPanel.new()
	_debug.flight = _flight
	_debug.dragon_requested.connect(func(index: int) -> void: _launch(index, true))
	_debug.exit_requested.connect(_return_to_player)
	_debug.close_requested.connect(_close_debug)
	_debug.reset_requested.connect(func() -> void: _confirmation.popup_centered())
	add_child(_debug)
	_layout()


func _close_debug() -> void:
	if _debug != null:
		remove_child(_debug)
		_debug.queue_free()
		_debug = null
		_flight.set_answer_input(true)


func _make_menu_button(title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.theme = DebugPanel.menu_theme()
	button.pressed.connect(action)
	return button


func _layout() -> void:
	var bounds := Finish.safe_bounds(self)
	var margin := clampf(bounds.size.y * 0.026, 12.0, 20.0)
	var header := clampf(bounds.size.y * 0.102, 52.0, 76.0)
	var top := bounds.position + Vector2(margin, margin * 0.46)
	_back.position = top
	_back.size = Vector2.ONE * header
	_profile_icon.position = Vector2(bounds.end.x - margin - header, top.y)
	_profile_icon.size = _back.size
	_player_button.size = Vector2(220, header * 0.73)
	_player_button.position = Vector2(bounds.end.x - margin - _player_button.size.x, top.y + header * 0.12)
	var title: Label = _selection.get_node("Title")
	title.position = Vector2(bounds.position.x, top.y)
	title.size = Vector2(bounds.size.x, header)

	var grid_top := top.y + header + margin * 0.35
	var card_size := Vector2((bounds.size.x - 4.0 * margin) / 3.0,
		(bounds.end.y - grid_top - 2.0 * margin) / 2.0)
	var card_order := [0,1,4,2,3,5]
	for position_index in _cards.size():
		var index: int = card_order[position_index]
		@warning_ignore("integer_division")
		var slot := Vector2(position_index % 3, position_index / 3)
		_cards[index].position = Vector2(top.x, grid_top) + slot * (card_size + Vector2.ONE * margin)
		_cards[index].size = card_size
	_selection.queue_redraw()

	_debug_button.size = Vector2(130, header * 0.68)
	_debug_button.position = Vector2(bounds.end.x - 270, top.y + header * 0.095)
	if _debug != null:
		_debug.size = Vector2(412, 0)
		_debug.position = Vector2(bounds.end.x - margin - _debug.size.x, top.y + header)


func _draw_selection() -> void:
	_selection.draw_texture_rect(VALLEY, Rect2(Vector2.ZERO, size), false, Color("#f8f2e4"))
	_selection.draw_rect(Rect2(Vector2.ZERO, size), Color("#f8eed585"))

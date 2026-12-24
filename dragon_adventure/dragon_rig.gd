extends Node2D
## Forest's approved lifecycle is a visual consumer of the round's accepted
## answers and current magic. Sun shares the same registered geometry and timing.

const Air := preload("res://dragon_adventure/forest/air_visual.gd")
const Landing := preload("res://dragon_adventure/forest/landing_visual.gd")
const Lifecycle := preload("res://dragon_adventure/forest/lifecycle_visual.gd")
const MoonStyle := preload("res://dragon_adventure/moon/style.gd")
enum State { HOVER, FLY, ANNOYED, LANDING, GROUNDED, TAKEOFF, LYING_DOWN, RESTING, RISING }

var dragon_index := 0
var state := State.HOVER
var grounding := 0.0 # 0 = air, 1 = seated, 2 = resting
var destination := 0.0
var magic := 0.0
var magic_target := 0.0
var reaction := 0.0
var veins: float:
	get: return smoothstep(0.0, 1.0, magic)
var flowers: float:
	get: return smoothstep(1.0, 2.0, magic)
var pearl: float:
	get: return smoothstep(2.0, 3.0, magic)

var air := Air.new()
var landing := Landing.new()
var lifecycle := Lifecycle.new()
var track := ""
var entry_clip := "Hover"
var entry_phase := 0.0
var _speed := 0.0
var _recover_after_grounding := false
var _cancel_recovery := false
var _cancel_sneeze_started := false
var _descent_deferred := false
var comet: Sprite2D
var comet_alpha := 0.0
var comet_time := 0.0
var comet_length := 70.0
var comet_lag_y := 0.0


func _ready() -> void:
	air.sun = dragon_index == 1
	air.moon = dragon_index == 4
	lifecycle.sun = air.sun
	lifecycle.moon = air.moon
	if air.moon:
		comet = Sprite2D.new()
		comet.texture = MoonStyle.COMET
		comet.centered = false
		comet.offset = Vector2(-1458,-110)
		comet.hide()
		add_child(comet)
	add_child(air)
	add_child(landing)
	add_child(lifecycle)
	lifecycle.bind_landing(landing)
	assert(air.available and lifecycle.available, "Missing registered Forest assets")
	lifecycle.prepare()
	air.set_clip("Hover")
	air.seek(lifecycle.HOVER_PHASE)


func show_magic(power: int, immediate := false) -> void:
	magic_target = 3.0 if power >= 10 else 2.0 if power >= 7 else 1.0 if power >= 3 else 0.0
	if immediate:
		magic = magic_target


func correct() -> void:
	air.correct()
	# Finish a requested landing/rest (including a cancelled recovery) first.
	if _cancel_recovery or destination > grounding:
		_recover_after_grounding = true
		return
	if grounding > 0.0:
		air.cancel_reaction()
	destination = 0.0
	_refresh_state()


func wrong(errors: int) -> void:
	_recover_after_grounding = false
	if _cancel_recovery:
		return
	if grounding > 0.0 and destination == 0.0:
		# The approved sneeze has a seated version. Finish Rising or reverse
		# Takeoff to its painted seated endpoint before playing that reaction.
		_cancel_recovery = true
		_cancel_sneeze_started = false
		destination = 1.0
		_refresh_state()
		return
	if errors >= 3:
		destination = 2.0
		air.cancel_reaction()
	elif destination == 2.0 or grounding > 1.0:
		destination = 2.0
		air.cancel_reaction()
	elif destination > grounding:
		# A new mistake cancels recovery intent but keeps the descent intact.
		return
	elif errors == 2:
		land()
	elif grounding == 0.0 or grounding == 1.0:
		destination = grounding
		annoy()
	else:
		# An input during takeoff/landing redirects the existing movement.
		destination = 1.0
		air.cancel_reaction()
	_refresh_state()


func annoy() -> void:
	if grounding == 0.0 and destination == 0.0:
		air.request_sneeze("Flight" if _speed >= 0.003 else "Hover")
	elif grounding == 1.0 and destination == 1.0:
		air.request_sneeze("Seated")
	_refresh_state()


func land() -> void:
	_recover_after_grounding = false
	_cancel_recovery = false
	air.cancel_reaction()
	destination = 1.0
	_refresh_state()


func takeoff() -> void:
	correct()


func rest() -> void:
	_recover_after_grounding = false
	_cancel_recovery = false
	air.cancel_reaction()
	destination = 2.0
	_refresh_state()


func _refresh_state() -> void:
	reaction = float(air.reaction_time >= 0.0)
	if grounding < destination and not _descent_deferred:
		state = State.LANDING if grounding < 1.0 else State.LYING_DOWN
	elif grounding > destination:
		state = State.RISING if grounding > 1.0 else State.TAKEOFF
	elif grounding == 2.0:
		state = State.RESTING
	elif grounding == 1.0:
		state = State.GROUNDED
	elif air.reaction_time >= 0.0:
		state = State.ANNOYED
	else:
		state = State.FLY if _speed >= 0.003 else State.HOVER


func can_advance() -> bool:
	return grounding == 0.0 and destination == 0.0 and track.is_empty()


func _advance_motion(delta: float) -> void:
	var remaining := delta
	while remaining > 0.000001 and grounding != destination:
		# Finish or reverse the current painted track before choosing the next
		# one at a shared registered endpoint. There are no queued reactions.
		if track.is_empty():
			if grounding < destination:
				track = "Landing" if grounding < 1.0 else "Lying down"
				if track == "Landing":
					entry_clip = air.clip
					entry_phase = air.phase_time
			else:
				track = "Rising" if grounding > 1.0 else "Takeoff"
		var endpoint := 0.0
		if destination > grounding:
			endpoint = 1.0 if grounding < 1.0 else 2.0
		else:
			endpoint = 1.0 if grounding > 1.0 else 0.0
		var seconds := lifecycle.duration(track)
		var step := minf(remaining, absf(endpoint-grounding)*seconds)
		grounding = move_toward(grounding, endpoint, step/seconds)
		remaining -= step
		if is_equal_approx(grounding, endpoint):
			grounding = endpoint
			if grounding == 0.0:
				if track == "Takeoff":
					air.set_clip("C_Balanced")
					air.seek(lifecycle.AIR_PHASE)
				else:
					air.set_clip(entry_clip)
					air.seek(entry_phase)
			track = ""
	_refresh_state()


func update_pose(delta: float, world_speed: float, view: Vector2, allow_descent := true) -> void:
	_speed = world_speed
	magic = move_toward(magic, magic_target, delta/1.25)
	_descent_deferred = not allow_descent and grounding == 0.0 and destination > 0.0
	var was_grounded := grounding > 0.0
	if not _descent_deferred:
		_advance_motion(delta)
	air.advance(delta, delta, true, true)
	if _cancel_recovery and grounding == 1.0 and track.is_empty():
		# Keep the entire reaction at the seated endpoint, then lower to rest.
		if air.reaction_time < 0.0:
			if not _cancel_sneeze_started:
				air.correct()
				_cancel_sneeze_started = air.request_sneeze("Seated")
			else:
				_cancel_recovery = false
				destination = 2.0
	if not _cancel_recovery and grounding == destination and _recover_after_grounding:
		_recover_after_grounding = false
		destination = 0.0
	_refresh_state()
	if view.x <= 0.0 or view.y <= 0.0 or not air.available or not lifecycle.available:
		return
	var factor := minf(view.y/800.0, view.x*0.30/680.0)
	var origin := Vector2(view.x*0.275-545.0*factor, view.y*0.944-765.181818*factor)
	var anchor := origin+Vector2(545,426)*factor
	air.hide()
	lifecycle.hide()
	if grounding == 0.0:
		air.set_clip("C_Balanced" if world_speed >= 0.003 or was_grounded else "Hover")
		air.show_air(anchor, factor, magic)
		_update_comet(delta,factor,air.tail_position)
		return
	if grounding == 1.0 and air.reaction_time >= 0.0 and air.reaction_is_seated:
		var frame := lifecycle.frame_for("seated")
		var foot := origin+(lifecycle._vec(frame["origin"])+Vector2(310,365)*float(frame["scale"]))*factor
		air.show_seat(foot,factor,magic)
		_update_comet(delta,factor,air.tail_position)
		return
	var mode := track
	var progress := 0.0
	match track:
		"Landing": progress = grounding
		"Takeoff": progress = 1.0-grounding
		"Lying down": progress = grounding-1.0
		"Rising": progress = 2.0-grounding
		_: mode = "Seated" if grounding == 1.0 else "Resting"
	var time := progress*lifecycle.duration(mode)
	lifecycle.show_paint(mode,time,origin,factor,magic)
	if lifecycle.current_key != lifecycle.AIR_KEY:
		_update_comet(delta,factor,lifecycle.tail_position)
		return
	# The landing starts on the live wingbeat. Takeoff ends at the exact
	# Candidate C sample that corresponds to its original airborne painting.
	if track == "Landing":
		air.set_clip(entry_clip)
		var goal := lifecycle.AIR_PHASE if entry_clip == "C_Balanced" else lifecycle.HOVER_PHASE
		var period := air.duration()
		var difference := fposmod(goal-entry_phase-0.18+period*0.5,period)-period*0.5
		var correction := clampf(difference,-0.06,0.12)*smoothstep(0.0,0.18,time)
		air.seek(fposmod(entry_phase+time+correction,period))
	else:
		air.set_clip("C_Balanced")
		air.seek(lifecycle.AIR_PHASE)
	air.show_air(anchor+lifecycle.artist_origin*factor, factor, magic, track == "Takeoff")
	lifecycle.hide()
	_update_comet(delta,factor,air.tail_position)


func _update_comet(delta: float, factor: float, tail_anchor: Vector2) -> void:
	if not air.moon: return
	comet_time += delta
	var active := magic_target == 3.0 and magic >= 2.98 and grounding == 0.0 and destination == 0.0
	comet_alpha = move_toward(comet_alpha,1.0 if active else 0.0,delta*3.5)
	comet_length = move_toward(comet_length,110.0 if _speed >= 0.003 else 62.0,delta*100.0)
	var width := comet_length*factor/0.31
	comet.scale = Vector2.ONE*width/comet.texture.get_width()
	comet.position = tail_anchor+Vector2(-7.0*factor,sin(comet_time*4.0)*2.0*factor)
	if not comet.visible:
		comet_lag_y = tail_anchor.y
	comet_lag_y = lerpf(comet_lag_y, tail_anchor.y, 1.0 - exp(-delta * 9.0))
	# Rotate about the artwork's attached tip so only the distant end has visible lag.
	var lag_angle := clampf(atan2(comet_lag_y - tail_anchor.y, width), -0.20, 0.20)
	comet.rotation = sin(comet_time*2.8)*0.065 - lag_angle
	comet.modulate = Color(1.0,1.0,1.0,comet_alpha*(0.83+0.09*sin(comet_time*5.0)))
	comet.visible = comet_alpha > 0.001

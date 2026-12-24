extends Node2D
## Gate 3 uses offline Gate 2.3 surface maps, with V3 materials evaluated in 2D.
const ROOT := "res://dragon_adventure/forest/assets/"
const V3 := "res://dragon_adventure/forest/assets/layers/"
const SurfaceShader := preload("botanical_surface.gdshader")
const SeatShader := preload("botanical_seat.gdshader")
const SunStyle := preload("res://dragon_adventure/sun/style.gd")
const MoonStyle := preload("res://dragon_adventure/moon/style.gd")
var sun := false
var moon := false
var tail := Sprite2D.new()
var tail_records: Dictionary = {}
var tail_position := Vector2.ZERO
const STABLE_GRID := 5
const STABLE_PAGE_FRAMES := STABLE_GRID*STABLE_GRID
var stable_group := ""
var stable_pages: Dictionary = {}
var stable_jobs: Dictionary = {}
var stable_atlas := AtlasTexture.new()
var carrier: Texture2D
var using_stable := false
var stable_hits := 0
var actor := Sprite2D.new()
var seat := Sprite2D.new()
var smoke := Sprite2D.new()
var material_air := ShaderMaterial.new()
var material_seat := ShaderMaterial.new()
var clip := "C_Balanced"
var phase_time := 0.0
var reaction_time := -1.0
var quiet := 0.0
var reaction_is_seated := false
var available := false
# Only a small look-ahead window is decoded. One set of GPU textures is reused.
const FRAME_WINDOW := 6
const TILE_SIZE := 300
const ATLAS_COLUMNS := [5,5,4,2]
const FRAME_BYTES := TILE_SIZE*TILE_SIZE*4*16
var sample_step := 1
var pending: Dictionary = {}
var decoded: Dictionary = {}
var atlas_textures: Array[ImageTexture] = []
var displayed_index := -1
var displayed_clip := ""
var late_frames := 0
var textures: Dictionary = {}
var transforms: Array = []
var reactions: Array = []
var effect: Array = []
var emission := Vector2.ZERO
var emitted := false
var active_key := ""

func _texture(path: String) -> ImageTexture:
	if not textures.has(path):
		var image := Image.new()
		var error := image.load_png_from_buffer(FileAccess.get_file_as_bytes(path.replace(".png", ".ftex")))
		if error != OK: return null
		if image == null or image.is_empty(): return null
		textures[path] = ImageTexture.create_from_image(image)
	return textures[path]

func _json(path: String) -> Array:
	if not FileAccess.file_exists(path): return []
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Array else []

func _ready() -> void:
	for node in [actor, seat, tail, smoke]:
		node.centered = false
		add_child(node)
		node.hide()
	if moon:
		tail.centered = true
		tail.texture = MoonStyle.CRESCENT
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"moon_tail_anchors.json"))
		if data is Dictionary: tail_records = data
	carrier = ImageTexture.create_from_image(Image.create_empty(450,450,false,Image.FORMAT_RGBA8))
	actor.texture = carrier
	stable_atlas.filter_clip = true
	seat.texture = ImageTexture.create_from_image(Image.create_empty(484,375,false,Image.FORMAT_RGBA8))
	material_air.shader = SurfaceShader
	material_seat.shader = SeatShader
	SunStyle.bind(material_air,sun)
	SunStyle.bind(material_seat,sun)
	MoonStyle.bind(material_air,moon)
	MoonStyle.bind(material_seat,moon)
	if sun or moon:
		MoonStyle.register_ground(material_seat,"seated",[[343.3,117.1],[395.5,104.4],[302.2,67.8]])
		SunStyle.register_ground(material_seat,"seated",[[343.3,117.1],[395.5,104.4],[302.2,67.8]],[229,245,19])
	actor.material = material_air
	seat.material = material_seat
	for i in range(1,4):
		material_air.set_shader_parameter("body_%d" % i,_texture(V3+"body_%d.png" % i))
		material_air.set_shader_parameter("wing_%d" % i,_texture(ROOT+"registered_art/wing_%d.png" % i))
		material_seat.set_shader_parameter("layer_%d" % i,_texture(V3+"seated_%d.png" % i))
	material_air.set_shader_parameter("sprigs",_texture(ROOT+"registered_art/wing_sprigs.png"))
	material_air.set_shader_parameter("expression_skin",_texture(ROOT+"registered_art/expression_00.png"))
	material_seat.set_shader_parameter("expression_skin",_texture(ROOT+"registered_art/seat_expression_00.png"))
	reactions = _json(ROOT+"reaction.json")
	effect = _json(ROOT+"effect.json")
	transforms = _json(ROOT+"surfaces/"+clip+"/head_transforms.json")
	available = transforms.size() == 68 and reactions.size() == 33 and effect.size() == 17 and FileAccess.file_exists(ROOT+"surfaces/Hover/0099.frame")
	hide()

func duration() -> float:
	return (68.0 if clip == "C_Balanced" else 100.0)/48.0

func set_clip(value: String) -> void:
	if value == clip: return
	var fraction := phase_time/duration()
	clip = value
	phase_time = fraction*duration()
	transforms = _json(ROOT+"surfaces/"+clip+"/head_transforms.json")
	decoded.clear()
	active_key = ""

func seek(value: float) -> void:
	phase_time = clampf(value,0.0,duration())

func advance(delta: float, step: float, moving: bool, loop: bool) -> void:
	sample_step = clampi(roundi(step*48.0),1,4)
	quiet = maxf(0.0,quiet-delta)
	if moving:
		phase_time += step
		if phase_time >= duration():
			phase_time = fposmod(phase_time,duration()) if loop else duration()
		if reaction_time >= 0.0:
			reaction_time += step
			if reaction_time >= (29.0 if reaction_is_seated else 33.0)/24.0:
				reaction_time = -1.0
				emitted = false

func request_sneeze(mode: String) -> bool:
	if mode not in ["Flight","Hover","Annoyed","Seated"]: return false
	var blocked := quiet > 0.0 or reaction_time >= 0.0
	quiet = 1.2
	if blocked: return false
	reaction_is_seated = mode == "Seated"
	reaction_time = 0.0
	emitted = false
	return true

func correct() -> void:
	quiet = 0.0

func cancel_reaction() -> void:
	reaction_time = -1.0
	emitted = false

func _decode_frame(key: String) -> Array[Image]:
	var images: Array[Image] = []
	var packed := FileAccess.get_file_as_bytes(ROOT+"surfaces/"+key+".frame")
	var pixels := packed.decompress(FRAME_BYTES,FileAccess.COMPRESSION_ZSTD)
	if pixels.size() != FRAME_BYTES: return images
	var offset := 0
	for columns in ATLAS_COLUMNS:
		var width: int = columns*TILE_SIZE
		var bytes: int = width*TILE_SIZE*4
		images.append(Image.create_from_data(width,TILE_SIZE,false,Image.FORMAT_RGBA8,pixels.slice(offset,offset+bytes)))
		offset += bytes
	return images

func _decode_job(key: String, job: Dictionary) -> void:
	job["images"] = _decode_frame(key)

func _collect() -> void:
	for key in pending.keys():
		var job: Dictionary = pending[key]
		if not WorkerThreadPool.is_task_completed(job["task"]): continue
		WorkerThreadPool.wait_for_task_completion(job["task"])
		if key.begins_with(clip+"/"): decoded[key] = job["result"].get("images", [])
		pending.erase(key)

func _atlas(index: int, exact: bool) -> int:
	_collect()
	var count := transforms.size()
	var key := "%s/%04d" % [clip,index]
	# At lower display rates there is no benefit in decoding every bypassed
	# 48 Hz sample. Look ahead at the current presentation cadence, retaining
	# a few recent frames in case the worker is slightly behind the clock.
	var wanted: Array[String] = []
	for offset in FRAME_WINDOW:
		wanted.append("%s/%04d" % [clip,(index+offset*sample_step)%count])
	for old: String in decoded.keys():
		var behind := posmod(index-int(old.get_file()),count)
		if old not in wanted and behind > 4:
			decoded.erase(old)
	for next in wanted:
		if pending.size() >= FRAME_WINDOW: break
		if next == active_key or pending.has(next) or decoded.has(next): continue
		var result := {"images": []}
		var task := WorkerThreadPool.add_task(_decode_job.bind(next,result),true)
		pending[next] = {"task":task,"result":result}
	if key == active_key: return displayed_index

	var selected := index
	var selected_key := key
	if not decoded.has(key) and displayed_clip == clip and not exact:
		var displayed_lag := posmod(index-displayed_index,count)
		for lag in range(1,mini(5,displayed_lag)):
			var candidate := "%s/%04d" % [clip,posmod(index-lag,count)]
			if decoded.has(candidate):
				selected = posmod(index-lag,count)
				selected_key = candidate
				break
		# Never make a musical-input frame wait for a continuous wingbeat.
		if not decoded.has(selected_key):
			late_frames += 1
			return displayed_index
		if selected != index: late_frames += 1

	var images: Array = decoded.get(selected_key,[])
	if images.is_empty():
		# Clip entry and fixed painted endpoints require their registered sample.
		# This happens once per entry, never for a continuous wingbeat.
		if pending.has(selected_key):
			var job: Dictionary = pending[selected_key]
			WorkerThreadPool.wait_for_task_completion(job["task"])
			images = job["result"].get("images",[])
			pending.erase(selected_key)
		else:
			images = _decode_frame(selected_key)
	if images.size() != 4: return displayed_index
	for i in 4:
		if atlas_textures.size() <= i:
			atlas_textures.append(ImageTexture.create_from_image(images[i]))
			material_air.set_shader_parameter(["uv_atlas","shade_atlas","base_atlas","underside_atlas"][i],atlas_textures[i])
		else:
			atlas_textures[i].update(images[i])
	decoded.erase(selected_key)
	active_key = selected_key
	displayed_index = selected
	displayed_clip = clip
	return selected

# Stable phase pages contain straight RGBA rendered with the same shader and
# original lookup data. Two pages cover the current phase and its next segment
# without decoding and uploading the full surface maps on every display frame.
func _decode_page(path: String, result: Dictionary) -> void:
	var image := Image.new()
	if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
		result["image"] = image

func _collect_pages(wanted: Array[String]) -> void:
	for key in stable_jobs.keys():
		var job: Dictionary = stable_jobs[key]
		if not WorkerThreadPool.is_task_completed(job["task"]): continue
		WorkerThreadPool.wait_for_task_completion(job["task"])
		var image: Image = job["result"].get("image")
		if key in wanted and image != null:
			stable_pages[key] = ImageTexture.create_from_image(image)
		stable_jobs.erase(key)

func _show_stable(index: int, anchor: Vector2, factor: float, magic: float) -> bool:
	var phase := roundi(magic)
	if not is_equal_approx(magic,float(phase)):
		_collect_pages([])
		stable_pages.clear()
		stable_group = ""
		return false
	var group := "%s/%d" % [clip,phase]
	if group != stable_group:
		stable_pages.clear()
		stable_group = group
	var page := int(index/STABLE_PAGE_FRAMES)
	var count := ceili(float(transforms.size())/STABLE_PAGE_FRAMES)
	var current := "%s_%02d" % [group,page]
	var following := "%s_%02d" % [group,(page+1)%count]
	var wanted: Array[String] = [current,following]
	_collect_pages(wanted)
	for key in stable_pages.keys():
		if key not in wanted: stable_pages.erase(key)
	for key in wanted:
		if stable_jobs.size() >= 2: break
		if stable_pages.has(key) or stable_jobs.has(key): continue
		var path := ROOT+("stable_moon/" if moon else "stable_sun/" if sun else "stable/")+key+".ftex"
		if not FileAccess.file_exists(path): continue
		var result := {}
		var task := WorkerThreadPool.add_task(_decode_page.bind(path,result),true)
		stable_jobs[key] = {"task":task,"result":result}
	if not stable_pages.has(current): return false
	var slot := index%STABLE_PAGE_FRAMES
	stable_atlas.atlas = stable_pages[current]
	stable_atlas.region = Rect2((slot%STABLE_GRID)*TILE_SIZE,int(slot/STABLE_GRID)*TILE_SIZE,TILE_SIZE,TILE_SIZE)
	actor.texture = stable_atlas
	actor.material = null
	actor.position = anchor-Vector2(545,426)*factor
	actor.scale = Vector2.ONE*factor*3.0
	if moon: _moon_tail(index,actor.position,factor,false)
	# Let any in-flight lookup work finish, then reclaim its decoded data.
	_collect()
	decoded.clear()
	using_stable = true
	stable_hits += 1
	return true

func _exit_tree() -> void:
	for job in pending.values():
		WorkerThreadPool.wait_for_task_completion(job["task"])
	pending.clear()
	decoded.clear()
	for job in stable_jobs.values():
		WorkerThreadPool.wait_for_task_completion(job["task"])
	stable_jobs.clear()
	stable_pages.clear()

func _vec(pair: Array) -> Vector2:
	return Vector2(float(pair[0]),float(pair[1]))

func _effect(index: int, nostril: Vector2, factor: float) -> void:
	if index < 0 or index >= effect.size(): return
	if not emitted:
		emission = nostril
		emitted = true
	var record: Dictionary = effect[index]
	if not record.visible: return
	var attach := 1.0-smoothstep(0.0,0.12,index/24.0)
	smoke.texture = _texture(ROOT+"registered_art/effect_%02d.png" % index)
	smoke.position = emission.lerp(nostril,attach)+_vec(record.offset)*factor
	smoke.scale = Vector2.ONE*factor
	smoke.show()

func _moon_tail(index: int, origin: Vector2, factor: float, visible_tip: bool) -> void:
	var frame: Array = tail_records[clip][index]
	var up := Vector2(frame[2],frame[3])
	var extent := 112.0*float(frame[4])*factor
	tail_position = origin+Vector2(frame[0],frame[1])*factor
	tail.position = tail_position+up*extent*0.07
	tail.rotation = Vector2.UP.angle_to(up)
	tail.scale = Vector2.ONE*extent/tail.texture.get_width()
	tail.visible = visible_tip


func show_air(anchor: Vector2, factor: float, magic: float, exact := false) -> void:
	show()
	actor.show()
	seat.hide()
	tail.hide()
	smoke.hide()
	var index := clampi(floori(phase_time*48.0+0.00001),0,transforms.size()-1)
	var active := reaction_time >= 0.0 and not reaction_is_seated
	if not active and not exact and _show_stable(index,anchor,factor,magic): return
	actor.texture = carrier
	actor.material = material_air
	stable_atlas.atlas = null
	index = _atlas(index,exact or using_stable)
	using_stable = false
	if index < 0: return
	actor.position = anchor-Vector2(545,426)*factor
	actor.scale = Vector2.ONE*factor*2.0
	if moon: _moon_tail(index,actor.position,factor,true)
	material_air.set_shader_parameter("magic",magic)
	material_air.set_shader_parameter("reacting",active)
	if not active: return
	var i := clampi(floori(reaction_time*24.0+0.00001),0,32)
	var reaction: Dictionary = reactions[i]
	var delta := _vec(reaction.delta)
	var angle := float(reaction.angle)
	material_air.set_shader_parameter("expression_skin",_texture(ROOT+"registered_art/expression_%02d.png" % i))
	material_air.set_shader_parameter("reaction_delta",delta)
	material_air.set_shader_parameter("reaction_angle",angle)
	var head: Dictionary = transforms[index]
	var p := (Vector2(627.5,187.8)-Vector2(518,230)).rotated(angle)+delta
	p = p.rotated(float(head.head_angle))+_vec(head.head_delta)+Vector2(518,230)+Vector2(90,150)
	_effect(i-16,actor.position+p*factor,factor)

func show_seat(foot: Vector2, factor: float, magic: float) -> void:
	show()
	actor.hide()
	seat.show()
	tail.hide()
	smoke.hide()
	var i := clampi(floori(reaction_time*24.0+0.00001),0,28)
	var t := i/24.0
	var recoil := smoothstep(0.06,0.30,t)*(1.0-smoothstep(0.30,0.45,t))
	var thrust := smoothstep(0.39,0.51,t)*(1.0-smoothstep(0.51,0.68,t))
	var settle := smoothstep(0.58,0.73,t)*(1.0-smoothstep(0.73,0.96,t))
	var delta := Vector2(-4.4*recoil+3.8*thrust,-1.2*recoil+0.7*thrust)
	var angle := deg_to_rad(-2.2*recoil+2.7*thrust-0.7*settle)
	var scale_factor := factor*92.0/66.0
	seat.position = foot-Vector2(310,365)*scale_factor
	seat.scale = Vector2.ONE*scale_factor
	if moon:
		var extent := MoonStyle.tail_size("seated")*scale_factor
		tail_position = seat.position+MoonStyle.tail_root("seated")*scale_factor
		tail.position = tail_position+Vector2(0,-extent*0.18)
		tail.rotation = 0.0
		tail.scale = Vector2.ONE*extent/tail.texture.get_width()
		tail.show()
	material_seat.set_shader_parameter("magic",magic)
	material_seat.set_shader_parameter("reaction_delta",delta)
	material_seat.set_shader_parameter("reaction_angle",angle)
	material_seat.set_shader_parameter("expression_skin",_texture(ROOT+"registered_art/seat_expression_%02d.png" % mini(i,24)))
	var p := (Vector2(403.3,127.2)-Vector2(327,167)).rotated(angle)+Vector2(327,167)+delta
	_effect(i-11,seat.position+p*scale_factor,factor)

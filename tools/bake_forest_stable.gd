extends SceneTree
## Cache the shared registered shader for Forest or Sun at stable magic
## phases. Run with the Godot Compatibility renderer, in a graphical session.

const Air := preload("res://dragon_adventure/forest/air_visual.gd")
const SunStyle := preload("res://dragon_adventure/sun/style.gd")
const MoonStyle := preload("res://dragon_adventure/moon/style.gd")
const TILE := 300
const GRID := 5
const PAGE_FRAMES := GRID*GRID
const OUTPUT := "res://dragon_adventure/forest/assets/stable/"


func _initialize() -> void:
	call_deferred("_bake")


func _bake() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(TILE,TILE)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var air := Air.new()
	air.sun = "--sun" in OS.get_cmdline_user_args()
	air.moon = "--moon" in OS.get_cmdline_user_args()
	var output := OUTPUT.replace("stable/","stable_moon/") if air.moon else OUTPUT.replace("stable/", "stable_sun/") if air.sun else OUTPUT
	viewport.add_child(air)
	# Capture straight RGBA, preserving the approved coverage without a
	# second blend against the transparent viewport.
	var material := air.material_air
	var inputs := {}
	for name in ["body_1","body_2","body_3","wing_1","wing_2","wing_3","sprigs","expression_skin"]:
		inputs[name] = material.get_shader_parameter(name)
	var shader := Shader.new()
	shader.code = material.shader.code.replace("render_mode unshaded;","render_mode unshaded, blend_disabled;")
	material.shader = shader
	for name in inputs:
		material.set_shader_parameter(name,inputs[name])
	SunStyle.bind(material,air.sun)
	MoonStyle.bind(material,air.moon)
	var anchor := Vector2(545,426)/3.0
	for clip: String in ["C_Balanced","Hover"]:
		air.set_clip(clip)
		var folder := output+clip
		DirAccess.make_dir_recursive_absolute(folder)
		var count := roundi(air.duration()*48.0)
		for phase in range(4):
			var page := Image.create_empty(TILE*GRID,TILE*GRID,false,Image.FORMAT_RGBA8)
			for index in count:
				var slot := index%PAGE_FRAMES
				air.seek(index/48.0)
				air.show_air(anchor,1.0/3.0,float(phase),true)
				await RenderingServer.frame_post_draw
				var sample := viewport.get_texture().get_image()
				sample.convert(Image.FORMAT_RGBA8)
				page.blit_rect(sample,Rect2i(0,0,TILE,TILE),Vector2i((slot%GRID)*TILE,(slot/GRID)*TILE))
				if slot == PAGE_FRAMES-1 or index == count-1:
					var path := "%s/%d_%02d.ftex" % [folder,phase,index/PAGE_FRAMES]
					var status := page.save_png(path)
					if status != OK:
						push_error("Stable dragon page could not be saved: "+path)
						quit(1)
						return
					page.fill(Color.TRANSPARENT)
			print(clip," phase ",phase,": ",count," samples")
	viewport.queue_free()
	await process_frame
	quit()

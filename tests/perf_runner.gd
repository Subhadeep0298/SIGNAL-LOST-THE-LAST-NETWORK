## Performance profile: frame-time components, draw calls, primitives,
## memory, lights and particles at fixed camera spots for each quality tier,
## plus the isolated cost of individual effects (toggle off, measure delta).
##
## Run with a real GPU window for meaningful numbers:
##   godot --path . --resolution 1280x720 --script res://tests/perf.gd
## In CI/containers it runs on a software rasteriser (llvmpipe): counts,
## memory and CPU-side times are valid, GPU time and FPS are not.
## Writes user://perf/perf_<label>.md and .csv.
extends Node

var FRAMES := 30
const SPOTS := {
	"workshop": Vector3(0, 0.05, 0.5),
	"workshop_bench": Vector3(-5.6, 0.05, -1.2),
	"street_van": Vector3(-6, 0.05, -20),
	"street_tower": Vector3(10, 0.05, -24),
	"street_store": Vector3(-8, 0.05, -36),
}

var rows: Array = []
var game: Game

func _rinfo(k: int) -> int:
	return RenderingServer.get_rendering_info(k)

func _count_lights() -> Dictionary:
	var total := 0
	var shadowed := 0
	var visible := 0
	for n in game.world.find_children("*", "Light3D", true, false):
		total += 1
		var l := n as Light3D
		if l.is_visible_in_tree():
			visible += 1
			if l.shadow_enabled:
				shadowed += 1
	return {"lights": total, "lights_visible": visible, "lights_shadowed": shadowed}

func _count_particles() -> Dictionary:
	var emitters := 0
	var amount := 0
	for n in game.world.find_children("*", "CPUParticles3D", true, false):
		var p := n as CPUParticles3D
		if p.is_visible_in_tree() and p.emitting:
			emitters += 1
			amount += p.amount
	for n in game.world.find_children("*", "GPUParticles3D", true, false):
		var p := n as GPUParticles3D
		if p.is_visible_in_tree() and p.emitting:
			emitters += 1
			amount += p.amount
	return {"emitters": emitters, "particles": amount}

## Averages FRAMES frames. Process/physics times come from Performance (CPU).
func sample() -> Dictionary:
	await get_tree().process_frame
	await get_tree().process_frame
	var vp := get_viewport()
	var acc := {"dc_3d": 0.0, "dc_shadow": 0.0, "dc_canvas": 0.0, "draw_calls": 0.0, "primitives": 0.0, "objects": 0.0, "process_ms": 0.0, "physics_ms": 0.0, "frame_ms": 0.0}
	var worst := 0.0
	var t_prev := Time.get_ticks_usec()
	for i in FRAMES:
		if DisplayServer.get_name() == "headless":
			await get_tree().process_frame   # no renderer: CPU-only profile
		else:
			await RenderingServer.frame_post_draw
		var t := Time.get_ticks_usec()
		var fm := (t - t_prev) / 1000.0
		t_prev = t
		acc["frame_ms"] += fm
		worst = maxf(worst, fm)
		acc["draw_calls"] += _rinfo(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		acc["dc_3d"] += vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		acc["dc_shadow"] += vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		acc["dc_canvas"] += vp.get_render_info(Viewport.RENDER_INFO_TYPE_CANVAS, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		acc["primitives"] += _rinfo(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		acc["objects"] += _rinfo(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
		acc["process_ms"] += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		acc["physics_ms"] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	var out := {}
	for k in acc.keys():
		out[k] = acc[k] / FRAMES
	out["frame_ms_worst"] = worst
	out["static_mem_mb"] = Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	out["video_mem_mb"] = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
	out["texture_mem_mb"] = Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0
	out["buffer_mem_mb"] = Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0
	out["nodes"] = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	out.merge(_count_lights())
	out.merge(_count_particles())
	return out

func goto(spot: String) -> void:
	game.player.position = SPOTS[spot]
	game.player.velocity = Vector3.ZERO
	game.camera.reset_view()
	game.camera.snap()
	await get_tree().create_timer(0.4).timeout

func record(label: String, quality: int, spot: String, data: Dictionary) -> void:
	data["case"] = label
	data["quality"] = ["Low", "Medium", "High"][quality]
	data["spot"] = spot
	rows.append(data)
	print("%-20s %-6s %-14s dc=%4d (3d %d shadow %d ui %d) prim=%7d obj=%4d frame=%.1fms proc=%.2fms phys=%.2fms vmem=%.0fMB lights=%d/%d sh=%d part=%d" % [label, data["quality"], spot, data["draw_calls"], data["dc_3d"], data["dc_shadow"], data["dc_canvas"], data["primitives"], data["objects"], data["frame_ms"], data["process_ms"], data["physics_ms"], data["video_mem_mb"], data["lights_visible"], data["lights"], data["lights_shadowed"], data["particles"]])

func set_quality(q: int) -> void:
	Settings.graphics_quality = q
	game.world.apply_quality()
	await get_tree().create_timer(0.3).timeout

func run() -> void:
	if OS.get_environment("SL_PERF_FRAMES") != "":
		FRAMES = int(OS.get_environment("SL_PERF_FRAMES"))
	var tag := OS.get_environment("SL_PERF_LABEL")
	if tag == "":
		tag = "run"
	var backup := FileAccess.get_file_as_bytes(Settings.PATH) if FileAccess.file_exists(Settings.PATH) else PackedByteArray()
	Settings.auto_quality = false   # measure each tier as is
	var main = load("res://scripts/main.gd").new()
	get_tree().root.add_child(main)
	await get_tree().create_timer(0.5).timeout
	main.start_new("3", "Perf")
	await get_tree().create_timer(0.5).timeout
	game = main.current
	for c in game.ui.root.get_children():
		if c is ChapterCard: c._finish()
	await get_tree().create_timer(0.8).timeout
	DialogueManager.skip_all()
	ResourceManager.set_solar(true)
	ResourceManager.set_breaker(true)
	ResourceManager.set_weather("rain")
	DialogueManager.skip_all()
	await get_tree().create_timer(0.5).timeout
	print("renderer: %s / %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor()])
	for q in [0, 1, 2]:
		await set_quality(q)
		for spot in SPOTS.keys():
			await goto(spot)
			record("baseline", q, spot, await sample())
	# Isolated effect costs at Medium/High on the busiest street spot.
	for q in [1, 2]:
		await set_quality(q)
		await goto("street_van")
		var base := await sample()
		record("all_on", q, "street_van", base)
		game.world.rain.visible = false
		if game.world.splashes: game.world.splashes.visible = false
		record("no_rain_particles", q, "street_van", await sample())
		game.world.rain.visible = true
		if game.world.splashes: game.world.splashes.visible = q >= 1
		for v in game.world._volumetrics: v.visible = false
		record("no_light_shafts", q, "street_van", await sample())
		for v in game.world._volumetrics: v.visible = true
		var lit := []
		for l in game.world.find_children("*", "Light3D", true, false):
			if l.visible and l != game.world.moon:
				lit.append(l)
				l.visible = false
		record("no_dynamic_lights", q, "street_van", await sample())
		for l in lit: l.visible = true
		if game.world.post_fx:
			var pv: bool = game.world.post_fx.visible
			game.world.post_fx.visible = false
			record("no_post_fx", q, "street_van", await sample())
			game.world.post_fx.visible = pv
	_write(tag)
	if backup.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.PATH))
	else:
		var f := FileAccess.open(Settings.PATH, FileAccess.WRITE)
		f.store_buffer(backup)
		f.close()
	SaveManager.delete_slot("3")
	SaveManager.delete_slot("auto")
	get_tree().quit()

func _write(tag: String) -> void:
	DirAccess.make_dir_recursive_absolute("user://perf")
	var cols := ["case", "quality", "spot", "draw_calls", "dc_3d", "dc_shadow", "dc_canvas", "primitives", "objects", "frame_ms", "frame_ms_worst", "process_ms", "physics_ms", "static_mem_mb", "video_mem_mb", "texture_mem_mb", "buffer_mem_mb", "nodes", "lights", "lights_visible", "lights_shadowed", "emitters", "particles"]
	var csv := FileAccess.open("user://perf/perf_%s.csv" % tag, FileAccess.WRITE)
	csv.store_line(",".join(cols))
	for r in rows:
		var vals := []
		for c in cols:
			var v = r.get(c, "")
			vals.append(("%.2f" % v) if v is float else str(v))
		csv.store_line(",".join(vals))
	csv.close()
	print("wrote ", ProjectSettings.globalize_path("user://perf/perf_%s.csv" % tag))

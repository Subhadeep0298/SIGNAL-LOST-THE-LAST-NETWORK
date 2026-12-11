## Where do the 3D draw calls go? Hides one group at a time (workshop,
## street, FX, high detail, player, lights) and reports the drop.
## Run: xvfb-run -a godot --path . --resolution 1280x720 --script res://tests/drawcall_breakdown.gd
extends Node
func dc() -> int:
	var t := 0
	for i in 4:
		await RenderingServer.frame_post_draw
		t += get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	return t / 4
func run():
	Settings.auto_quality = false
	var main = load("res://scripts/main.gd").new()
	get_tree().root.add_child(main)
	await get_tree().create_timer(0.3).timeout
	main.start_new("3", "P")
	await get_tree().create_timer(0.5).timeout
	var game = main.current
	for c in game.ui.root.get_children():
		if c is ChapterCard: c._finish()
	await get_tree().create_timer(0.5).timeout
	DialogueManager.skip_all()
	ResourceManager.set_solar(true); ResourceManager.set_breaker(true)
	for q in [1, 2]:
		Settings.graphics_quality = q
		game.world.apply_quality()
		for spot in [Vector3(0,0.05,0.5), Vector3(-6,0.05,-20)]:
			game.player.position = spot
			game.camera.snap()
			await get_tree().create_timer(0.3).timeout
			var base := await dc()
			var parts := {}
			for nm in ["Workshop", "Street", "FX", "DetailHigh"]:
				var n = game.world.get_node_or_null(nm)
				if n == null: continue
				n.visible = false
				parts[nm] = base - await dc()
				n.visible = true
			game.player.visible = false
			parts["player"] = base - await dc()
			game.player.visible = true
			var lights := []
			for l in game.world.find_children("*", "Light3D", true, false):
				if l.visible: lights.append(l); l.visible = false
			parts["all_lights_off"] = base - await dc()
			for l in lights: l.visible = true
			var other := 0
			for c in game.world.get_children():
				if c is Node3D and not (c.name in ["Workshop","Street","FX","DetailHigh"]) and c.visible:
					other += 1
			print("q%d %s 3d=%d  removed-by-hiding: %s  (other world children %d)" % [q, spot, base, parts, other])
	get_tree().quit()

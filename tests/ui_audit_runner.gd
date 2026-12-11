## Runs the layout audit across aspect ratios, safe insets and UI scales.
extends Node

signal finished(code: int)

const PANELS := ["inventory", "missions", "bench", "radio", "network", "power", "research", "storage", "wardrobe", "settings", "save_slots", "pause", "workshop_menu"]

func configs() -> Array:
	var out: Array = []
	var Audit = load("res://tests/ui_audit.gd")
	for aspect in Audit.ASPECTS.keys():
		for inset in [Vector4(-1, -1, -1, -1), Vector4(60, 0, 0, 0), Vector4(0, 0, 60, 24)]:
			for scale in [1.0, 1.3]:
				out.append({"aspect": aspect, "size": Audit.ASPECTS[aspect], "inset": inset, "scale": scale})
	return out

func label(cfg: Dictionary) -> String:
	var ins: Vector4 = cfg["inset"]
	var s := "none" if ins.x < 0 else "L%d R%d B%d" % [ins.x, ins.z, ins.w]
	return "%s inset:%s ui:%.2f" % [cfg["aspect"], s, cfg["scale"]]

## Applies a config. UI scale goes through Settings so the game's own code path is used.
func apply(cfg: Dictionary) -> void:
	var win := get_tree().root
	SafeArea.override = cfg["inset"]
	Settings.ui_scale = cfg["scale"]
	Settings.apply_ui_scale(win)
	win.size = cfg["size"]
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().root.size_changed.emit()
	await get_tree().process_frame

func run_audit(verbose := true) -> Dictionary:
	var Audit = load("res://tests/ui_audit.gd")
	# Panels may save settings; keep the developer's file untouched.
	var backup := FileAccess.get_file_as_bytes(Settings.PATH) if FileAccess.file_exists(Settings.PATH) else PackedByteArray()
	var old_size := get_tree().root.size
	var main = load("res://scripts/main.gd").new()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	var results := {}
	var vp: Viewport = get_tree().root
	for cfg in configs():
		await apply(cfg)
		var a = Audit.new()
		var name := label(cfg)
		# Main menu (a fresh one per configuration)
		var menu_layer := CanvasLayer.new()
		var menu: Control = load("res://scripts/ui/main_menu.gd").new()
		menu.theme = UITheme.get_theme()
		menu_layer.add_child(menu)
		add_child(menu_layer)
		await get_tree().process_frame
		await get_tree().process_frame
		a.audit_tree(name + " | main menu", menu, vp, cfg["scale"])
		menu_layer.queue_free()
		if not (main.current is Game):
			main.start_new("3", "Audit")
			await get_tree().process_frame
			await get_tree().process_frame
			for c in main.current.ui.root.get_children():
				if c is ChapterCard: c._finish()
			await get_tree().create_timer(0.7).timeout
			DialogueManager.skip_all()
			await get_tree().process_frame
		var game: Game = main.current
		ResourceManager.set_solar(true)
		ResourceManager.set_breaker(true)
		# Worst-case content: unlocked blueprints, advanced bench (long texts).
		for t in ["basic_circuits", "radio_receivers"]:
			if not ResearchManager.researched.has(t):
				ResearchManager.researched.append(t)
		Settings.assembly_mode_advanced = true
		Settings.show_touch_controls = true
		game.ui.hud._apply_settings()
		await get_tree().process_frame
		a.audit_tree(name + " | HUD", game.ui.hud, vp, cfg["scale"])
		a.audit_hud_overlap(name + " | HUD", game.ui.hud)
		for p in PANELS:
			game.ui.open_panel(p, {"mode": "save"} if p == "save_slots" else ({"console": true} if p == "network" else {}))
			await get_tree().process_frame
			await get_tree().process_frame
			var panel: Control = game.ui.current_panel
			if panel:
				if p == "bench":
					panel._select("fm_receiver")
					await get_tree().process_frame
					var br: Rect2 = panel.board.get_global_rect()
					if br.size.y < 170.0 or br.size.x < 300.0:
						a.issues.append("%s | bench: circuit board squeezed to %s" % [name, br.size.round()])
				a.audit_tree(name + " | " + p, panel, vp, cfg["scale"])
				a.audit_panel_fit(name + " | " + p, panel, vp)
			game.ui.close_panels()
		DialogueManager.start("intro")
		await get_tree().create_timer(0.3).timeout
		a.audit_tree(name + " | dialogue", game.ui.dialogue, vp, cfg["scale"])
		DialogueManager.skip_all()
		await get_tree().process_frame
		results[name] = a.issues
		if verbose:
			print("-- %s: %d issues" % [name, a.issues.size()])
			for i in a.issues:
				print("     ", i)
	SafeArea.override = Vector4(-1, -1, -1, -1)
	Settings.assembly_mode_advanced = false
	Settings.ui_scale = 1.0
	Settings.apply_ui_scale(get_tree().root)
	SaveManager.delete_slot("3")
	SaveManager.delete_slot("auto")
	main.queue_free()
	await get_tree().process_frame
	get_tree().root.size = old_size
	if backup.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.PATH))
	else:
		var f := FileAccess.open(Settings.PATH, FileAccess.WRITE)
		f.store_buffer(backup)
		f.close()
	Settings.load_settings()
	Settings.apply_ui_scale()
	return results

func run() -> void:
	await get_tree().process_frame
	var r: Dictionary = await run_audit(true)
	var total := 0
	for k in r.keys():
		total += r[k].size()
	print("\nUI AUDIT: %d issues across %d configurations" % [total, r.size()])
	finished.emit(0)

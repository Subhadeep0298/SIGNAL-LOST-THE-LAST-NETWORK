extends CanvasLayer
# Runtime extension for the packaged 4.6 campaign. Do not change its save schema.
const Art = preload("res://afterlight/ink.gd")
const Cover = preload("res://afterlight/cover.gd")
const Navigator = preload("res://afterlight/nav.gd")
const Book = preload("res://afterlight/book.gd")
const Night = preload("res://afterlight/night.gd")
const FACES=["player","mara","bill","leila","ravi","tomas","asha","sam","noor","elena","warden","halden"]
var city
var hero
var faces
var nav
var game
var sheet
var menu
var player_face
var old_pause=false
var old_process=0
var last_line=""
var preferences=ConfigFile.new()
var save
var gs
var inv
var quest
var data
var resources
var dm
var audio
var ui
var show_route = true
var campaign = false
var fields = Art.new()

func _ready():
	layer=70
	process_mode=Node.PROCESS_MODE_ALWAYS
	for pair in [["save","SaveManager"],["gs","GameState"],["inv","InventoryManager"],["quest","QuestManager"],["data","Data"],["resources","ResourceManager"],["dm","DialogueManager"],["audio","AudioManager"],["ui","UIManager"]]:
		set(pair[0],get_node("/root/"+pair[1]))
	city=preload("res://afterlight/city.gd").new()
	add_child(city)
	city.start(self)
	preferences.load("user://afterlight.cfg")
	show_route=preferences.get_value("play","route",true)
	hero=load("res://afterlight/studio.webp")
	faces=load("res://afterlight/faces.webp")
	get_tree().node_added.connect(on_added)
	tree_exiting.connect(func(): fields.free())
	# The recipe is simplified. Clarify the difference between tuning and FM detection.
	var fm=data.blueprint("fm_receiver")
	if fm and fm.learning_notes.size()>=2:
		fm.learning_notes[1]="This board models tuning and audio. A diode alone cannot recover FM. A real receiver needs a frequency discriminator or an equivalent demodulator."

func face_rect(s):
	var i=FACES.find(s)
	if i<0 or not faces:return Rect2()
	var wh=faces.get_size()/Vector2(4,3)
	return Rect2(wh*Vector2(i%4,floori(i/4.0)),wh).grow(-3)

func sfx(id,vol=-6.0):
	audio.play_sfx(id,vol,0.022)

func on_added(n):
	if not (n is Control or n is Node3D) or not n.get_script():return
	match n.get_script().resource_path:
		"res://scripts/ui/main_menu.gd":dress_menu.call_deferred(n)
		"res://scripts/game.gd":dress_game.call_deferred(n)
		"res://scripts/ui/chapter_card.gd":dress_card.call_deferred(n)
		"res://scripts/ui/credits_panel.gd":credits.call_deferred(n)

func credits(n):
	if not is_instance_valid(n):return
	for lab in n.find_children("*","Label",true,false):
		if "vertical slice" in lab.text.to_lower() or "v0.3" in lab.text:
			lab.text="Version 4.0.0"

func dress_menu(n):
	if not is_instance_valid(n) or not n.is_inside_tree():return
	menu=n
	n.get_child(0).hide()
	n.set_process(false)
	var scene=Cover.new()
	n.add_child(scene)
	n.move_child(scene,n.panel_layer.get_index())
	scene.setup(self,n)

func dress_card(n):
	if not is_instance_valid(n) or n.get_child_count()<2:return
	var view=TextureRect.new()
	view.texture=hero
	view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	view.modulate=Color(.66,.74,.82,.39)
	n.add_child(view)
	n.move_child(view,1)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for l in n.find_children("*","Label",true,false):
		l.add_theme_color_override("font_shadow_color",Color("040911"))
		l.add_theme_constant_override("shadow_offset_y",3)
		l.add_theme_constant_override("shadow_outline_size",5)
		if l.text.begins_with("CHAPTER"):l.add_theme_color_override("font_color",Art.AMBER)
	for b in n.find_children("*","Button",true,false): fields.paint(b,true)

func dress_game(n):
	if not is_instance_valid(n) or not n.is_inside_tree():return
	game=n
	city.home(n)
	last_line=""
	var hud=game.ui.hud
	nav=Navigator.new()
	hud.add_child(nav)
	hud.move_child(nav,1)
	nav.setup(self)
	var right=hud.find_children("*","Button",true,false)
	for b in right:
		if b!=hud.interact_btn and b!=hud.run_btn: fields.paint(b,false,22)
	# Keep the action button's live affordances and the original touch callbacks.
	var dialogue=game.ui.dialogue
	var style=fields.plate(Color("081624fa"),Art.STEEL,1,10)
	style.border_width_left=5
	style.border_color=Art.AMBER
	style.content_margin_left=21
	style.content_margin_right=20
	style.content_margin_top=12
	style.content_margin_bottom=12
	dialogue.card.add_theme_stylebox_override("panel",style)
	dialogue.text_label.add_theme_color_override("font_color",Art.PALE)
	player_face=TextureRect.new()
	player_face.mouse_filter=Control.MOUSE_FILTER_IGNORE
	player_face.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	player_face.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	player_face.hide()
	dialogue.add_child(player_face)
	n.tree_exiting.connect(game_exit, CONNECT_ONE_SHOT)

func game_exit():
	if is_instance_valid(sheet):close_page()
	game=null
	nav=null
	player_face=null

func playing():
	return is_instance_valid(game) and game.is_inside_tree()

func _process(_dt):
	if not playing() or not is_instance_valid(player_face):return
	var dlg=game.ui.dialogue
	if not dlg.visible:
		last_line=""
		return
	var l=dlg._line
	if not l is Dictionary or l.is_empty():return
	var voice=str(l.get("speaker",""))
	var what=str(dlg._full)
	var key=voice+"|"+what
	if key!=last_line:
		last_line=key
		var sub=face_rect(voice)
		player_face.visible=sub.has_area()
		if player_face.visible:
			var atlas=AtlasTexture.new()
			atlas.atlas=faces
			atlas.region=sub
			player_face.texture=atlas
			player_face.modulate.a=.05
			player_face.create_tween().tween_property(player_face,"modulate:a",1,.19)
		if not what.is_empty():
			var history=gs.world.get("afterlight_log",[])
			if history.is_empty() or history.back()[1]!=what:
				history.append([voice,what,gs.clock_string()])
				if history.size()>60:history.pop_front()
				gs.world["afterlight_log"]=history
	if player_face.visible:
		var w=clamp(dlg.card.position.y-92,80,172)
		player_face.size=Vector2(w,w)
		player_face.position=dlg.card.position-Vector2(0,w+6)
		player_face.visible=dlg.card.position.y>w+7

func available():
	return playing() and not game.ui.is_blocking() and not get_tree().paused and not game._travelling and not is_instance_valid(sheet)

func begin_page(new_page):
	if not is_instance_valid(sheet):
		campaign=playing()
		old_pause=get_tree().paused
		if campaign:
			old_process=game.ui.process_mode
			game.ui.process_mode=Node.PROCESS_MODE_DISABLED
			game.player.joystick_vector=Vector2.ZERO
		elif is_instance_valid(menu):menu.process_mode=Node.PROCESS_MODE_DISABLED
		get_tree().paused=true
	else:
		sheet.hide()
		sheet.queue_free()
	sheet=new_page
	add_child(sheet)
	sfx("ui_open")

func book(tab="Map"):
	begin_page(Book.new())
	sheet.setup(self,tab)

func night(from_book=false):
	begin_page(Night.new())
	sheet.setup(self,from_book)

func close_page():
	if not is_instance_valid(sheet):return
	sheet.hide()
	sheet.queue_free()
	sheet=null
	get_tree().paused=old_pause
	if campaign and is_instance_valid(game) and is_instance_valid(game.ui):
		game.ui.process_mode=old_process
		game.player.joystick_vector=Vector2.ZERO
	elif is_instance_valid(menu):menu.process_mode=Node.PROCESS_MODE_INHERIT
	sfx("ui_close")

func _input(e):
	if e is InputEventKey and e.pressed and not e.echo:
		if is_instance_valid(sheet):
			if e.keycode==KEY_ESCAPE or e.keycode==KEY_BACK or e.keycode==KEY_F1:sheet.back()
			else:sheet.handle(e)
			get_viewport().set_input_as_handled()
		elif e.keycode==KEY_F1 and available():
			get_viewport().set_input_as_handled()
			book()

func pref(section,key,value):
	preferences.set_value(section,key,value)
	preferences.save("user://afterlight.cfg")

extends "res://afterlight/ink.gd"
var old = {}
var last = {}
var box = Rect2()
var origin := Vector2.ZERO
var rng = RandomNumberGenerator.new()
var rain = []
var resume = false

func setup(host,menu):
	app = host
	fit()
	center = Vector2(max(0,(size.x-1500)*0.26), (size.y-720)*0.5).floor()
	for b in menu.find_children("*","Button",true,false):
		old[b.text.get_slice(" ",0)] = b
		if b.text=="New Game": old["New"]=b
	resume = not app.save.latest_slot().is_empty()
	if resume: last = app.save.slot_info(app.save.latest_slot())
	var top=290
	btn("CONTINUE" if resume else "NEW GAME",78,top,414,68,launch.bind("Continue" if resume else "New"),true,29)
	if resume:
		btn("New game",78,top+84,199,56,launch.bind("New"))
		btn("Load game",293,top+84,199,56,launch.bind("Load"))
	else:
		btn("Field manual",78,top+84,414,56,app.book.bind("Manual"))
	btn("Night Shift    /    radio challenge",78,top+154,414,60,app.night.bind(false),false,23)
	btn("Settings",78,top+230,199,56,launch.bind("Settings"))
	btn("Credits",293,top+230,199,56,launch.bind("Credits"))
	if not OS.has_feature("mobile") and old.has("Quit"):
		btn("Quit",78,632,104,50,launch.bind("Quit"),false,21)
	if app.hero:
		var ts=app.hero.get_size()
		var k=max(size.x/ts.x,size.y/ts.y)
		box=Rect2(Vector2((size.x-ts.x*k)*0.76,(size.y-ts.y*k)*0.37),ts*k)
		origin=box.position
	for i in 128:
		rain.append(Vector3(rng.randf_range(.40,.92),rng.randf_range(0,0.7),rng.randf_range(0.28,0.83)))
	modulate.a = 0.2
	create_tween().tween_property(self,"modulate:a",1.0,0.42)

func launch(key):
	if old.has(key) and not old[key].disabled:
		app.sfx("ui_open")
		old[key].pressed.emit()

func _process(delta):
	animate(delta)
	if get_viewport_rect().size != size:
		call_deferred("remake")
		set_process(false)

func remake():
	var parent=get_parent()
	cut()
	rain.clear()
	setup(app,parent)
	set_process(true)

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),INK)
	if app.hero:
		draw_texture_rect(app.hero, box, false)
		for point in rain:
			var wy=fposmod(point.y+tick*point.z,0.64)
			var wx=point.x-wy*.04
			if wx>0.765 and wy>0.32:continue
			var at=origin+Vector2(wx,wy)*box.size
			line(at,at+Vector2(-1,15)*point.z,Color(0.67,0.85,0.99,0.2*point.z))
		for yy in [.119,.234,.32]:
			var p=box.position+box.size*Vector2(.716,yy)
			var light = pow(max(0.0,sin(tick*2.6)),5.0)
			for n in 6:
				draw_circle(p,3.0+n*2.8, Color(1,.21,.07,light*.09))
			draw_circle(p,2.2,Color(1,.86,.65,light))
		for i in 40:
			var x=size.x*0.6*i/40
			draw_rect(Rect2(x,0,ceil(size.x*.015)+1,size.y), Color(.02,.055,.09,.69*(1.0-smoothstep(.38,1.0,i/40.0))))
	draw_set_transform(center)
	pulse(81,63,TEAL,13)
	txt("S I X   C H A P T E R S     /     F O U R   E N D I N G S",163,70,19,TEAL)
	txt("SIGNAL",74,167,111,PALE)
	txt("LOST",74+BOLD.get_string_size("SIGNAL",HORIZONTAL_ALIGNMENT_LEFT,-1,111).x+18,167,111,AMBER)
	txt("T H E    L A S T    N E T W O R K",81,213,29,PALE)
	if resume:
		txt("%s    /    %s    /    CH. %d" % [str(last.get("player_name","Kai")).left(14).to_upper(),last.get("clock",""),int(last.get("chapter",1))],80,266,21,TEAL,HORIZONTAL_ALIGNMENT_LEFT,436)
	else:
		txt("DAY 09     /     06:00     /     WORKSHOP",81,266,21,DIM)
	var start=80 if OS.has_feature("mobile") else 205
	txt("V 4.0.0     /     OFFLINE",start,665,19,DIM)
	var rx=size.x-center.x-263
	panel(rx,622,202,60,Color("06111dd9"),Color("8a9ca24a"))
	draw_circle(Vector2(rx+22,652),4+sin(tick*3.6)*1.2,AMBER)
	txt("104.3",rx+40,664,37,PALE)
	txt("MHz",rx+131,663,22,AMBER)

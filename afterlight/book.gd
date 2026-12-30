extends "res://afterlight/ink.gd"
const BUILDER=preload("res://scripts/circuit/circuit_builder.gd")
const PAGES=[
	["First light","Start at the cot. Walk a few steps up and right to the power station. Connect solar and close the main breaker. Check that the bench has power, then inspect the old receiver in the north-east corner."],
	["Moving around","Drag on the left side to walk. Tap Run to move faster and the large action button to use a nearby object. On desktop use WASD, E to interact and F1 for this guide. Enable touch controls under Settings if hidden."],
	["Finding a station","Open Field Guide, choose a dot on the local map and follow its gold trail. Tap the active objective button to cancel your pin. Red circles show the live yard hazards. The workshop door faces north. The route board on the street leads to other districts."],
	["Packing for the street","Take the toolkit from the bench drawer before salvaging the car. Check the supply shelf for food and water. Items in storage count at the bench. Carry the things you will use outside."],
	["At the bench","Research Basic Circuits first. In guided assembly, choose a part and tap its matching slot. Wire the highlighted pins in pairs. If the LED stays dark, check polarity and make sure the loop returns to the battery."],
	["Planning a rest","In Power, compare the battery now with its estimated charge in one, three or six hours. Cut loads in the planner to see their effect. Set the real switches at the workshop before you rest."],
	["Reading the radio","A high peak means energy on a frequency. Center the tuning line and watch the signal-to-noise ratio. A directional antenna needs to face a transmitter. Gain helps reception in that direction at the expense of other angles."],
	["Night Shift","These are practice recordings made before the blackout. Tap a peak on the spectrum, rotate the beam toward the strongest reading and copy the signal. The first recovery of each recording in a campaign earns RF experience."],
	["Saving progress","Use the pause menu to save a slot. The cot also saves when you rest. Each character has a separate field log and radio rewards. Night Shift personal bests are shared on this device."]
]
const ADVICE={
	"m01_silence":"The power station is just above the cot. Start with the solar input, then close the breaker.",
	"m02_dead_air":"Inspect the radio first. Use the research station on the opposite wall. Your starter components are already in storage.",
	"m03_parts_run":"Grab the toolkit in the bench drawer before heading out. Tap a part in the Parts tab to trace its source.",
	"m04_receiver":"Check Parts before soldering. A weak station may take a few seconds to resolve once the dial is centered.",
	"m05_voices":"Scan slowly. Pause near each peak long enough to hear whether it repeats.",
	"m06_height":"Check the abandoned van for a fuse. The maintenance cabinet and the bench drawer both hold copper wire.",
	"m07_first_connection":"Check the dumpster for elements and the van for coax. Direction matters more than raw power.",
	"c2_01_echoes":"Move to a different district between captures. Several recordings from the same place count only once.",
	"c3_02_crossing":"Two nearly parallel bearings make a poor fix. Move sideways across the city before taking the second reading.",
	"c4_03_far":"Check the time of day and change band if the path is poor. Fine-tune the beam on the strongest reading.",
	"c5_02_bus":"Air comes first. Keep the racks cool before giving them a load.",
	"c6_03_rollcall":"Read your earliest journal entries. If you took a path in, how would you retrace it?"
}
var tab
var nav
var q
var blueprint="led_tester"
var scale_map=6.0
var centre_world=Vector2.ZERO
var points={}
var scroller
var bp_ids=[]
var menu_only=false
var help_text
var selected_id=""
var map_rect=Rect2(58,194,556,364)
var scope_zoom=false

func setup(host,start):
	app=host
	fit()
	menu_only=not app.campaign
	nav=app.nav
	tab=start
	q={}
	bp_ids=["led_tester"]
	if not menu_only:
		q=app.quest.current_objective()
		var mid=q.mission.id if q.has("mission") else ""
		if mid not in ["m01_silence","m02_dead_air"] or app.gs.chapter>1:bp_ids.append("fm_receiver")
		if mid=="m07_first_connection" or app.gs.chapter>=2:bp_ids.append("yagi_antenna")
		if app.gs.chapter>=3:bp_ids.append("lna_preamp")
		if app.gs.chapter>=4:bp_ids.append("hf_transceiver")
		if app.gs.chapter>=6:bp_ids.append("lantern_uplink")
		blueprint=bp_ids.back()
		selected_id=nav.current_target
	build()

func back():
	app.close_page()

func handle(e):
	if e.keycode==KEY_TAB and not menu_only:
		var tabs=["Map","Parts","Power","Log","Manual"]
		turn(tabs[(tabs.find(tab)+1)%tabs.size()])

func _process(dt):
	animate(dt)
	if size!=get_viewport_rect().size:
		fit()
		build()

func turn(t):
	app.sfx("relay_click")
	tab=t
	build()

func build():
	cut()
	queue_redraw()
	btn("Close",1060,34,170,58,back)
	if not menu_only:
		var i=0
		for t in ["Map","Parts","Power","Log","Manual"]:
			btn(t,301+i*110,34,101,58,turn.bind(t),t==tab)
			i+=1
		btn("Night Shift",853,34,185,58,app.night.bind(true))
	match tab:
		"Map":build_map()
		"Parts":parts()
		"Power":plan_power()
		"Log":history()
		"Manual":manual()

func pin(id):
	nav.pin=id
	app.show_route=true
	app.pref("play","route",true)
	nav.refresh()
	app.close_page()

func trail_toggle():
	app.show_route=not app.show_route
	app.pref("play","route",app.show_route)
	build()

func project(p):
	return map_rect.get_center()+(p-centre_world)*scale_map

const SURVEY={
	"grass":"2b493d","cast":"374b56","tar":"21303c","paver":"55483d",
	"deck":"405965","tin":"51727a","earth":"5b4639","wood":"66563d",
	"sea":"08263e","tile":"264652","ballast":"444442","brick":"623e3c",
	"stone":"575746","steel":"475c68"
}
var survey={}
var origin=Vector2.ZERO
var limits=Rect2()

func terrain(rect,key):
	var part=rect.intersection(limits)
	var r=Rect2(project(part.position),part.size*scale_map).intersection(map_rect)
	if part.has_area() and r.has_area():
		draw_rect(r,Color(SURVEY.get(key,"425362")))

func draw_plan():
	terrain(limits,survey.base)
	for p in survey.patches:
		var extent=Vector2(p[2],p[3])
		terrain(Rect2(origin+Vector2(p[0],p[1])-extent*.5,extent),p[4])
	var district=nav.owner_world.get_meta("zone","home")
	for wall in nav.walls:
		if district=="harbor" and wall.size.y>20 and wall.size.x>5:continue
		if district=="platform" and wall.size.x>8 and wall.get_center().y>origin.y:continue
		var r=Rect2(project(wall.position),wall.size*scale_map).intersection(map_rect)
		if r.has_area():
			draw_rect(r,Color("101f2b"))
			draw_rect(r,Color("648595"),false,1.1)
	if district=="substation":
		for site in nav.owner_world.hazard_spots:
			var middle=project(origin+Vector2(site[0].x,site[0].z))
			var radius=site[1]*scale_map
			if map_rect.grow(-radius).has_point(middle):
				draw_circle(middle,radius,Color("eb653b55"))
				draw_arc(middle,radius,0,TAU,28,DANGER,1.6)
	var used=[]
	for p in points.values()+[project(nav.here)]:
		used.append(Rect2(p-Vector2(10,10),Vector2(20,20)))
	for tag in survey.tags:
		var p=project(origin+Vector2(tag[0],tag[1]))
		if not map_rect.has_point(p):continue
		var label_width=BOLD.get_string_size(tag[2],HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+10
		for delta in [0,-22,22,-43,43]:
			var box=Rect2(p.x-label_width*.5,p.y-10+delta,label_width,20)
			if not map_rect.grow(-2).encloses(box):continue
			var free=true
			for other in used:
				if other.intersects(box):
					free=false
					break
			if not free:continue
			used.append(box.grow(3))
			draw_rect(box,Color("0a1824ba"))
			txt(tag[2],box.position.x+5,box.position.y+15,16,Color("e1d9b8"))
			break

func build_map():
	nav.refresh()
	points.clear()
	var bounds=Rect2(nav.here,Vector2(.2,.2))
	for id in nav.stations:
		if nav.valid(id):bounds=bounds.expand(nav.xy(nav.stations[id]))
	survey=app.city.manifest.zones[nav.owner_world.get_meta("zone","home")]
	origin=nav.xy(nav.owner_world)
	var bb=survey.bounds
	limits=Rect2(origin+Vector2(bb[0],bb[1]),Vector2(bb[2]-bb[0],bb[3]-bb[1]))
	bounds=bounds.merge(limits).grow(1.5)
	centre_world=bounds.get_center()
	scale_map=min(map_rect.size.x/bounds.size.x,map_rect.size.y/bounds.size.y)
	if scope_zoom:
		centre_world=nav.here
		scale_map=max(22.0,scale_map*1.8)
		if abs(nav.here.x)<8.1 and abs(nav.here.y)<6.2 and nav.area=="Workshop district":
			centre_world=Vector2.ZERO
			scale_map=27.0
	for id in nav.stations:
		if not nav.valid(id):continue
		var p=project(nav.xy(nav.stations[id]))
		if map_rect.grow(-5).has_point(p):points[id]=p
	var t="Zoom in" if not scope_zoom else "Show all"
	btn(t,446,129,166,50,zoom,false,21)
	btn("Trail   /   "+("On" if app.show_route else "Off"),60,622,180,53,trail_toggle,false,21)
	btn("Follow objective" if not nav.quest_at.is_empty() else "Clear pin",249,622,361,53,pin.bind(""),false,22)
	var title="Free exploration"
	var objective="Use Map to travel between districts. Check your bag for outstanding tasks."
	var hint="Tap a dot to see what is there. Select Follow to mark the walk. Zoom in for close stations."
	if q.has("mission"):
		title=q.mission.title
		objective=q.objective.text
		hint=ADVICE.get(q.mission.id,q.mission.description)
	block(title,668,171,532,54,36,PALE,true)
	block(objective,668,229,522,85,21)
	block(hint,668,333,518,102,19,DIM)
	help_text=block("",669,504,520,55,25,PALE,true)
	update_pin()

func zoom():
	scope_zoom=not scope_zoom
	build()

func update_pin():
	if has_node("Follow"):
		var old=get_node("Follow")
		remove_child(old)
		old.queue_free()
	var ok=nav.valid(selected_id)
	var s="Tap a station on the map"
	if ok:
		s=nav.stations[selected_id].get_prompt()
		var d=nav.xy(nav.stations[selected_id]).distance_to(nav.here)
		s+="   /   "+str(roundi(d))+" m"
	help_text.text=s
	var follow=btn("Follow this pin",668,590,526,66,pin.bind(selected_id),true)
	follow.name="Follow"
	follow.disabled=not ok

func _gui_input(ev):
	if tab!="Map" or not ev is InputEventMouseButton or not ev.pressed:return
	var at=ev.position-center
	if not map_rect.has_point(at):return
	var nearest=""
	var d=30.0
	for k in points:
		if points[k].distance_to(at)<d:
			nearest=k
			d=points[k].distance_to(at)
	if not nearest.is_empty():
		selected_id=nearest
		update_pin()
		app.sfx("scan_tick")
		queue_redraw()

func map_draw():
	panel(42,119,586,570)
	panel(642,119,592,570)
	txt(nav.area,62,164,27,PALE,HORIZONTAL_ALIGNMENT_LEFT,377)
	draw_rect(map_rect,Color("071823"))
	for x in 21:
		var px=map_rect.position.x+x*26
		line(Vector2(px,194),Vector2(px,558),Color("18313f"))
	for y in 15:
		line(Vector2(58,194+y*26),Vector2(614,194+y*26),Color("18313f"))
	draw_plan()
	for f in nav.trail:
		var p=project(Vector2(f.x,f.z))
		if map_rect.has_point(p):draw_circle(p,2,AMBER)
	for k in points:
		var spot=points[k]
		var color=AMBER if k==nav.quest_at else Color("91b5c8")
		if k.begins_with("npc_"):color=Color("c7a4ee")
		draw_circle(spot,6.9,INK)
		draw_circle(spot,4.9,color)
		if k==selected_id:
			draw_arc(spot,12+2*sin(tick*4),0,TAU,36,AMBER,2.5,true)
	var me=project(nav.here)
	draw_circle(me,8.2,INK)
	draw_circle(me,6,TEAL)
	draw_arc(me,10,0,TAU,24,TEAL,1.5,true)
	txt("N",73,223,21,DIM)
	txt("YOU",78,592,18,TEAL)
	txt("TASK",132,592,18,AMBER)
	txt("PEOPLE",195,592,18,Color("c7a4ee"))
	txt("STATIONS",275,592,18,DIM)
	txt("CH. %02d    /    %s" % [app.gs.chapter,app.gs.clock_string()],669,161,20,TEAL)
	line(Vector2(668,322),Vector2(1190,322))
	line(Vector2(668,455),Vector2(1190,455))
	txt("SELECTED LOCATION",669,495,20,AMBER)

func scroll_at(x,y,w,h):
	scroller=ScrollContainer.new()
	scroller.position=center+Vector2(x,y)
	scroller.size=Vector2(w,h)
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroller)
	var col=VBoxContainer.new()
	col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation",10)
	scroller.add_child(col)
	return col

func entry(col,name2,body,tag="",action=Callable(),color=TEAL):
	var card=PanelContainer.new()
	var sty=plate(PANEL,STEEL)
	sty.set_content_margin_all(15)
	card.add_theme_stylebox_override("panel",sty)
	var h=HBoxContainer.new()
	h.add_theme_constant_override("separation",18)
	var v=VBoxContainer.new()
	v.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var title=Label.new()
	title.text=name2
	title.add_theme_font_override("font",BOLD)
	title.add_theme_font_size_override("font_size",23)
	title.add_theme_color_override("font_color",color)
	title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	v.add_child(title)
	if not body.is_empty():
		var label=Label.new()
		label.text=body
		label.add_theme_color_override("font_color",PALE)
		label.add_theme_font_size_override("font_size",19)
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		v.add_child(label)
	h.add_child(v)
	if action.is_valid():
		var b=Button.new()
		paint(b,false,20)
		b.text=tag
		b.custom_minimum_size=Vector2(144,52)
		b.pressed.connect(action)
		h.add_child(b)
	card.add_child(h)
	col.add_child(card)

func cycle(delta):
	blueprint=bp_ids[posmod(bp_ids.find(blueprint)+delta,bp_ids.size())]
	build()

func parts():
	var bp=app.data.blueprint(blueprint)
	btn("<  Prev",53,138,134,57,cycle.bind(-1),false,22).disabled=bp_ids.size()==1
	btn("Next  >",1096,138,132,57,cycle.bind(1),false,22).disabled=bp_ids.size()==1
	var needs=BUILDER.parts_used(bp)
	for id in bp.extra_cost:needs[id]=needs.get(id,0)+bp.extra_cost[id]
	var col=scroll_at(52,217,713,463)
	var missing=0
	for item in needs:
		var n=app.inv.total_count(item)
		var enough=n>=needs[item]
		var src=""
		var note=""
		if not enough:
			missing+=1
			for cid in app.gs.world.get("containers",{}):
				if app.gs.world.containers[cid].get(item,0)>0 and nav.valid(cid):
					src=cid
					break
			if item in ["transistor_npn","speaker"] and nav.valid("car") and not app.gs.has_flag("car_salvaged"):src="car"
			if src!="":note=nav.stations[src].get_prompt()
			else:note="Check traders, contracts or another district."
		entry(col,"%d / %d     %s" % [n,needs[item],app.data.item_name(item)],note,"Pin source",pin.bind(src) if src!="" else Callable(),TEAL if enough else AMBER)
	var title="All parts accounted for" if missing==0 else ("One part type missing" if missing==1 else "%d part types missing" % missing)
	block(title,817,240,381,54,29,TEAL if missing==0 else AMBER,true)
	block("Counts include your bag and workshop storage. Research and station power are checked at the bench.",817,304,383,130,19,DIM)
	block(bp.learning_notes[0] if bp.learning_notes.size() else bp.description,817,451,376,118,20)
	if nav.valid("electronics_bench"):btn("Pin electronics bench",816,601,379,59,pin.bind("electronics_bench"))

func history():
	var col=scroll_at(56,140,1176,533)
	var log_entries=app.gs.world.get("afterlight_log",[]).duplicate()
	log_entries.reverse()
	if log_entries.is_empty():entry(col,"On standby","The last 60 lines of dialogue appear here as you play.")
	for row in log_entries:
		var who=row[0]
		var person=app.data.characters.get(who)
		var speaker=person.display_name if person else "Field log"
		if who=="player":speaker=app.gs.player_name
		if speaker=="":speaker="Field log"
		entry(col,speaker+"    /    "+row[2],row[1],"",Callable(),AMBER if who=="player" else TEAL)

func manual():
	var col=scroll_at(56,134,1176,546)
	for row in PAGES:entry(col,row[0],row[1])

func _draw():
	backdrop()
	txt("FIELD MANUAL" if menu_only else "FIELD GUIDE",51,76,43)
	line(Vector2(50,109),Vector2(1230,109))
	if tab=="Map":map_draw()
	if tab=="Power":power_draw()
	if tab=="Parts":
		txt(app.data.blueprint(blueprint).display_name,202,177,31,PALE,HORIZONTAL_ALIGNMENT_CENTER,875)
		panel(792,217,436,463)

# Preview load shedding against the live workshop. Never send commands to the station.
var excluded=[]
var watts={}
var draw_w=0.0
var in_w=0.0
var charge=0.0
var cap=0.0
var interval=3
var left=0.0

func plan_power():
	var m=app.resources
	charge=m.battery_wh
	cap=m.battery_capacity()
	in_w=m.solar_watts()
	watts=m.load_breakdown()
	draw_w=m.load_watts()
	for k in excluded:draw_w-=watts.get(k,0.0)
	draw_w=max(0.0,draw_w)
	left=clamp(charge+(in_w-draw_w)*interval,0.0,cap)
	var col=scroll_at(65,221,500,367)
	for key in watts:
		var active=watts[key]>0
		var off=key in excluded
		var title=key.capitalize()+"    /    "+("%.0f W" % watts[key] if active else "Idle")
		var can_change=key in m.circuits and active
		var action=toggle_load.bind(key) if can_change else Callable()
		entry(col,title,"","Restore" if off else "Cut load",action,DIM if off or not active else TEAL)
	btn("Reset",66,603,141,56,reset_power,false,22)
	if nav.valid("power_station"):btn("Pin power station",224,603,341,56,pin.bind("power_station"),false,22)
	for i in 3:
		var hrs=[1,3,6][i]
		btn("%d h" % hrs,865+105*i,151,94,52,set_hours.bind(hrs),interval==hrs,22)
	var note="This estimate holds sunlight and demand steady. Change real circuits at the power station."
	if not m.main_breaker:note="The breaker is open. Restore power at the station to see active loads. This planner only simulates changes."
	elif left<=0 and draw_w>in_w:note="The battery may run out before you get back. Try cutting an active load here, then switch it off at the station. Sunlight may change."
	block(note,651,527,532,124,19,DIM)

func reset_power():
	excluded.clear()
	interval=3
	build()

func toggle_load(k):
	if k in excluded:excluded.erase(k)
	else:excluded.append(k)
	app.sfx("relay_click")
	build()

func set_hours(h):
	interval=h
	build()

func power_draw():
	panel(42,126,551,560)
	panel(614,126,620,560)
	txt("SIMULATE LOAD CUTS",66,184,26,TEAL)
	txt("TIME AWAY",651,184,24,PALE)
	txt("SOLAR",651,253,19,DIM)
	txt("LOAD",848,253,19,DIM)
	txt("NET",1043,253,19,DIM)
	txt("%d W" % roundi(in_w),651,301,38,TEAL)
	txt("%d W" % roundi(draw_w),848,301,38,PALE)
	txt("%+d W" % roundi(in_w-draw_w),1043,301,38,AMBER if draw_w>in_w else TEAL)
	line(Vector2(651,326),Vector2(1190,326))
	var current=clampf(charge/max(1.0,cap),0,1)
	var future=left/max(1.0,cap)
	for i in 2:
		var soc=current if i==0 else future
		var y=370+i*80
		txt("BATTERY NOW" if i==0 else "ESTIMATE IN %d H" % interval,651,y,22,PALE)
		txt("%d Wh    /    %d%%" % [roundi(charge if i==0 else left), roundi(soc*100)],912,y,22,PALE,HORIZONTAL_ALIGNMENT_RIGHT,277)
		draw_rect(Rect2(651,y+12,537,14),STEEL)
		draw_rect(Rect2(651,y+12,soc*537,14),DANGER if soc<.12 else (TEAL if soc>=current else AMBER))
	var balance="Gaining charge" if in_w>draw_w else "Charge stable"
	if in_w<draw_w:balance="Estimated reserve    /    %.1f hours" % (charge/(draw_w-in_w))
	txt(balance,651,520,23,AMBER)

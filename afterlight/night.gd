extends "res://afterlight/ink.gd"
# Pre-blackout field tests. Values are in tenths of a MHz and degrees clockwise.
const CUTS=[
	["bill","Last bus","Maple Row","I held the fourteen at the last stop for a woman carrying a birthday cake. She put it on the front seat. Paid for two tickets, if you can believe it.","One ticket would have done. I always save the front seat.",[962,70]],
	["asha","Kettle test","Kestrel University","We lost a mark because our transmitter whistled whenever we made tea. I moved the aerial. The whistle stayed. Then we unplugged the kettle.","Please log that as a successful kettle test.",[1018,235]],
	["ravi","Store credit","Lamington Market","Someone keeps leaving broken radios on my step. Fixed the last one and left it outside with a bill. This morning there were two more.","The bill was paid in eggs. Fair enough.",[910,135]],
	["tomas","The long way","Bus depot","The driver says the bus is pulling left. I drove it round the block twice. There is a bakery on the left. I think I found the problem.","Bought six rolls to be certain.",[1056,315]],
	["noor","Above the rain","Kestrel Ridge","There is a chair on this roof, a saucer, and a very good view of the ferry. Whoever brought the chair up here tied it to the chimney.","I have tied the saucer to the chair.",[997,193]],
	["leila","Visiting hours","St. Agnes","If the man driving the fourteen calls, tell him his daughter has eaten. There was a paper bag at reception. Two sandwiches, cut into triangles.","I am thirty-six. He still cuts the crusts off.",[938,35]]
]
const SCOPE=Rect2(79,233,667,172)
const DIAL=Vector2(997,325)
var tape=0
var phase="shelf"
var freq=978
var beam=0.0
var goal=962
var azimuth=70.0
var drag=""
var elapsed=0.0
var copied=0.0
var assisted=false
var book_link=false
var hiss
var earned=0
var points=0
var record=false
var random_run=false
var last_note=-100.0
var decoys=[]
var marks=[]
var helper
var sound=true
var record_key=""

func setup(host,from_book):
	app=host
	fit()
	book_link=from_book
	hiss=AudioStreamPlayer.new()
	hiss.stream=app.audio.get_stream("radio_static",true)
	hiss.bus="SFX"
	hiss.volume_db=-40
	hiss.process_mode=Node.PROCESS_MODE_ALWAYS
	app.add_child(hiss)
	tree_exiting.connect(remove_sound)
	sound=app.preferences.get_value("play","hiss",true)
	shelf()

func remove_sound():
	if is_instance_valid(hiss):
		hiss.stop()
		hiss.queue_free()

func back():
	if phase!="shelf":
		shelf()
	elif book_link:app.book("Map")
	else:app.close_page()

func best(key):
	return int(app.preferences.get_value("night",key,0))

func _process(dt):
	animate(dt)
	if get_viewport_rect().size!=size:
		var before=center
		fit()
		for kid in get_children():
			if kid is Control:kid.position+=center-before
	if phase!="tune":return
	elapsed+=dt
	if hiss.playing:
		hiss.volume_db=lerp(-16.0,-40.0,quality())
	if locked():
		copied=min(1.0,copied+dt/(1.6+tape*.15))
		if copied>=1.0:finish()
	else:
		copied=max(0.0,copied-.27*dt)

func shelf():
	phase="shelf"
	cut()
	drag=""
	hiss.stop()
	btn("Back",1065,36,162,58,back)
	for i in 6:
		var col=i%3
		var row=floori(i/3.0)
		var x=55+col*398
		var y=185+row*196
		var k=best("cut"+str(i))
		var c=btn("Replay" if k>0 else "Tune in",x+133,y+107,218,50,start.bind(i,false),k==0 and i==0,22)
		c.name="Slot"+str(i)
	btn("Shuffle frequencies",861,601,362,63,start.bind(randi_range(0,5),true))
	block("Tune the peaks. Turn the antenna. Hold the signal long enough to recover each test recording.",56,103,1141,59,21,DIM)
	queue_redraw()

func start(i,shuffle=false):
	tape=i
	phase="tune"
	random_run=shuffle
	cut()
	record_key="cut"+str(tape) if not shuffle else "shuffle"
	freq=978
	beam=0
	assisted=false
	elapsed=0.0
	copied=0
	azimuth=CUTS[i][5][1] if not shuffle else randi_range(31,329)
	goal=CUTS[i][5][0] if not shuffle else randi_range(901,1060)
	decoys=[]
	if i>=1 or shuffle:decoys.append(rotate_freq(goal,61))
	if i>=3 or shuffle:decoys.append(rotate_freq(goal,-44))
	marks=[]
	for k in 48:
		marks.append(randf()*TAU)
	make_controls()
	app.sfx("relay_click")
	if sound:hiss.play()
	queue_redraw()

func rotate_freq(f,d):
	return 895+posmod(f-895+d,171)

func make_controls():
	btn("Recordings",1044,34,183,59,shelf)
	btn("Hint",888,34,138,59,assist)
	var switcher=btn("Noise on" if sound else "Noise off",699,34,170,59,toggle_noise)
	switcher.name="Noise"
	btn("- 0.1",80,445,145,57,nudge.bind(-1))
	btn("+ 0.1",597,445,145,57,nudge.bind(1))
	btn("- 5°",831,445,119,57,rotate_by.bind(-5))
	btn("+ 5°",1044,445,119,57,rotate_by.bind(5))
	helper=block("",86,580,838,71,20,PALE)
	helper.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	helper.text="Tap the tallest peak, then drag around the compass until the beam meter fills. Hold both settings steady."
	if not decoys.is_empty():helper.text="Tap a peak. If you catch a test tone, try another peak. Rotate the beam until the meter fills. Keep it steady."

func toggle_noise():
	sound=not sound
	app.pref("play","hiss",sound)
	get_node("Noise").text="Noise on" if sound else "Noise off"
	if sound:hiss.play()
	else:hiss.stop()

func handle(ev):
	if phase!="tune":return
	match ev.keycode:
		KEY_LEFT:nudge(-1)
		KEY_RIGHT:nudge(1)
		KEY_UP:rotate_by(5)
		KEY_DOWN:rotate_by(-5)
		KEY_H:assist()

func nudge(n):
	freq=clampi(freq+n,880,1080)
	click()

func rotate_by(n):
	beam=fposmod(beam+n,360.0)
	click()

func click():
	if tick-last_note>.075:
		last_note=tick
		app.sfx("scan_tick",-11)

func assist():
	assisted=true
	helper.text="Service sheet   /   %.1f MHz   ·   %03d° clockwise from north. Tap the graph and compass, then use the small steps to trim." % [goal/10.0,azimuth]

func _gui_input(e):
	if phase!="tune":return
	if e is InputEventMouseButton:
		if e.pressed:
			var p=e.position-center
			if SCOPE.grow(10).has_point(p):drag="freq"
			elif p.distance_to(DIAL)<136:drag="beam"
			change(p)
		else:drag=""
	elif e is InputEventMouseMotion and not drag.is_empty():change(e.position-center)

func change(p):
	if drag=="freq":
		freq=clampi(roundi(880+(p.x-SCOPE.position.x)*200/SCOPE.size.x),880,1080)
	elif drag=="beam" and p.distance_to(DIAL)>12:
		beam=fposmod(round(rad_to_deg((p-DIAL).angle())+90.0),360.0)
	click()

func fine():
	return abs(freq-goal)<=(2 if tape<2 else 1)

func angle_error():
	return abs(wrapf(beam-azimuth,-180.0,180.0))

func locked():
	return fine() and angle_error()<=tolerance()

func tolerance():
	return 17.0 if tape<=1 else (11.0 if tape<4 else 7.0)

func strength():
	return pow(.5+.5*cos(deg_to_rad(angle_error())),3.0)

func quality():
	return (.08+strength()*.92)*exp(-.035*pow(float(freq-goal),2))

func finish():
	if phase!="tune":return
	phase="copy"
	hiss.stop()
	app.sfx("signal_lock",-3)
	drag=""
	points=maxi(100,1000-roundi(elapsed*7.5)-(250 if assisted else 0))
	record=points>best(record_key)
	if record:app.pref("night",record_key,points)
	earned=0
	var c=CUTS[tape]
	if app.campaign:
		var key="afterlight_cut_"+str(tape)
		if not app.gs.has_flag(key):
			earned=15
			app.gs.set_flag(key,true)
			app.gs.add_xp("rf",earned)
			app.gs.add_journal(key,"Night Shift / "+c[1],c[3]+" "+c[4],"note")
			app.save.request_autosave()
	cut()
	btn("Recordings",65,586,258,66,shelf)
	btn("Try again",345,586,236,66,start.bind(tape,random_run))
	btn("Shuffle again" if random_run else ("Next recording" if tape<5 else "Return"),846,586,365,66,proceed,true)
	block(c[3],437,244,704,162,24,PALE)
	block(c[4],437,410,702,83,22,TEAL)

func proceed():
	if random_run:start(randi_range(0,5),true)
	elif tape<5:start(tape+1)
	else:back()

func _draw():
	backdrop()
	txt("NIGHT SHIFT",55,79,51)
	line(Vector2(55,107),Vector2(1225,107))
	if phase=="shelf":
		draw_shelf()
	elif phase=="tune":
		draw_receiver()
	else:draw_copy()

func draw_shelf():
	txt("FIELD TEST ARCHIVE    /    BEFORE THE BLACKOUT",363,71,22,TEAL)
	var solved=0
	for i in 6:
		var k=best("cut"+str(i))
		if k>0:solved+=1
		var x=55+i%3*398
		var y=185+floori(i/3.0)*196
		panel(x,y,375,176)
		portrait(CUTS[i][0],Rect2(x+16,y+21,103,103))
		txt("%02d    /    %s" % [i+1,"BEST   "+str(k) if k>0 else "UNCOPIED"],x+136,y+38,18,TEAL if k>0 else DIM)
		txt(CUTS[i][1],x+135,y+70,27,PALE)
		txt(CUTS[i][2],x+136,y+94,18,DIM)
		for j in 6:draw_rect(Rect2(x+18+17*j,y+141,12,6),AMBER if j<=i else STEEL)
	txt("%d / 6   RECOVERED" % solved,56,625,26,TEAL)
	txt("SHUFFLE BEST    /    %d" % best("shuffle"),57,656,21,DIM)

func fx(f):
	return SCOPE.position.x+SCOPE.size.x*(f-880)/200.0

func draw_receiver():
	txt("TEST   %02d    /    %s" % [tape+1,CUTS[tape][1].to_upper()],355,70,22,TEAL)
	panel(55,137,713,395)
	panel(790,137,434,395)
	panel(55,552,1169,123)
	txt("01    /    FREQUENCY",81,184,24,TEAL)
	txt("%.1f" % (freq*.1),398,203,58,PALE,HORIZONTAL_ALIGNMENT_RIGHT,263)
	txt("MHz",671,202,26,DIM)
	var screen=Color("061721")
	draw_rect(SCOPE,screen)
	for i in 11:
		var x=fx(880+20*i)
		line(Vector2(x,233),Vector2(x,404),Color("1e404c"))
		txt(str(88+2*i),x-23,427,18,DIM,HORIZONTAL_ALIGNMENT_CENTER,46)
	for h in 5:line(Vector2(79,235+h*40),Vector2(746,235+h*40),Color("193743"))
	var path=PackedVector2Array()
	for i in 401:
		var f=880+i*.5
		var peak=.8*exp(-.048*pow(f-goal,2))
		for d in decoys:peak+=.67*exp(-.062*pow(f-d,2))
		var y=385-165*peak-6*sin(i*.28+tick*2)-7*sin(i*2.2+tick*8+marks[i%48])
		var x=fx(f)
		path.append(Vector2(x,y))
		if i%2==0:line(Vector2(x,y),Vector2(x,402),Color("66dac921"),3)
	draw_polyline(path,TEAL,2.2,true)
	var px=fx(freq)
	draw_rect(Rect2(px-5,233,10,172),Color("ffb96938"))
	line(Vector2(px,233),Vector2(px,405),AMBER,2.5)
	draw_colored_polygon(PackedVector2Array([Vector2(px-9,232),Vector2(px+9,232),Vector2(px,244)]),AMBER)
	var status="SEARCH"
	for d in decoys:
		if abs(d-freq)<4:status="TEST TONE"
	if fine():status="ON FREQUENCY"
	txt(status,232,482,24,TEAL if fine() else AMBER,HORIZONTAL_ALIGNMENT_CENTER,358)
	txt("02    /    ANTENNA",820,184,24,TEAL)
	txt("%03d°" % roundi(beam),1042,192,39,PALE,HORIZONTAL_ALIGNMENT_RIGHT,139)
	var point=Vector2.UP.rotated(deg_to_rad(beam))
	var rim=DIAL
	draw_circle(rim,104,screen)
	for i in 72:
		var v=Vector2.UP.rotated(i*TAU/72)
		line(rim+v*100,rim+v*(86 if i%9==0 else 94),DIM if i%9==0 else STEEL,1.75)
	for j in 4:
		var p=rim+Vector2.UP.rotated(j*PI*.5)*72
		txt(["N","E","S","W"][j],p.x-12,p.y+7,19,DIM,HORIZONTAL_ALIGNMENT_CENTER,24)
	draw_circle(rim,48,Color("142e3d"))
	draw_arc(rim,48,0,TAU,78,STEEL,2,true)
	draw_colored_polygon(PackedVector2Array([rim+point*94,rim+point.orthogonal()*8,rim-point.orthogonal()*8]),AMBER)
	draw_circle(rim,12,INK)
	draw_circle(rim,5,AMBER)
	for i in 16:
		draw_rect(Rect2(1138,420-i*12,40,7),TEAL if i<roundi(strength()*16) and fine() else STEEL)
	txt("AIM",1140,220,17,DIM)
	txt("%3.1f s" % elapsed,952,595,25,DIM)
	txt("%d%%" % roundi(copied*100),1083,595,26,TEAL,HORIZONTAL_ALIGNMENT_RIGHT,100)
	draw_rect(Rect2(949,615,236,11),STEEL)
	draw_rect(Rect2(949,615,236*copied,11),TEAL)
	if locked():txt("RECORDING",950,657,21,AMBER)
	elif fine():txt("TURN TO PEAK",950,657,21,AMBER)
	else:txt("TUNE FIRST",950,657,21,AMBER)

func draw_copy():
	var c=CUTS[tape]
	txt("SIGNAL COPIED   /   %03d°    %.1f MHz" % [azimuth,goal*.1],366,72,24,TEAL)
	panel(63,144,1149,403)
	portrait(c[0],Rect2(96,178,291,291))
	txt(app.data.character(c[0]).display_name,97,514,27,PALE)
	txt(c[1],435,224,43,PALE)
	txt("NEW BEST   "+str(points) if record else str(points)+" PTS",886,218,24,AMBER,HORIZONTAL_ALIGNMENT_RIGHT,281)
	txt("+15 RF XP    /    JOURNAL UPDATED" if earned else "%.1f s    /    %s" % [elapsed,"ASSISTED" if assisted else "MANUAL LOCK"],438,521,20,DIM)

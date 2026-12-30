extends "res://afterlight/ink.gd"
# Build the route from the actual room's collision geometry, including the north door.
const STEP = 0.4
var grid
var walls=[]
var stations={}
var owner_world
var current_target=""
var pin=""
var trail=PackedVector3Array()
var label=""
var refresh_time = 0.0
var tool
var area=""
var here = Vector2.ZERO
var target_xy = Vector2.ZERO
var quest_at=""
var active_route=false
var distance=0.0

func setup(a):
	app=a
	fit()
	process_mode=Node.PROCESS_MODE_INHERIT
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	tool=btn("FIELD GUIDE",0,0,206,56,open,false,22)
	tool.position=Vector2(size.x-220,82)
	tool.add_theme_color_override("font_color",TEAL)
	refresh()

func open():
	if app.available():
		refresh()
		app.book()

func xy(n):
	return Vector2(n.global_position.x,n.global_position.z)

func _process(dt):
	if not app.playing():return
	tick+=dt
	refresh_time-=dt
	if size!=get_viewport_rect().size:
		size=get_viewport_rect().size
		tool.position=Vector2(size.x-220,82)
	if refresh_time<=0:
		refresh_time=.25
		refresh()
	tool.visible=app.available()
	active_route=tool.visible and app.show_route and not trail.is_empty()
	if tool.visible or active_route:queue_redraw()

func refresh():
	var g=app.game
	if not is_instance_valid(g) or not is_instance_valid(g.player):return
	var w=g.world
	area="Workshop district"
	if is_instance_valid(g.labs_world) and g.in_labs():
		w=g.labs_world
		area="Basement laboratories"
	elif is_instance_valid(g.district) and g.district.is_visible_in_tree():
		w=g.district
		area=w.data.display_name
	if not is_instance_valid(w):return
	if not is_instance_valid(owner_world) or owner_world!=w:
		owner_world=w
		pin=""
		rebuild()
	stations=w.interactables.duplicate()
	here=xy(g.player)
	var q=app.quest.current_objective()
	quest_at=""
	if not q.is_empty() and q.has("objective"):
		for id in q.objective.get("markers",[]):
			if valid(id):
				quest_at=id
				break
	if quest_at.is_empty() and q.has("objective") and not q.objective.get("markers",[]).is_empty() and valid("district_exit"):
		quest_at="district_exit"
	if not valid(pin):pin=""
	if not pin.is_empty() and xy(stations[pin]).distance_to(here)<1.12 and g.player.current_target==stations[pin]:pin=""
	current_target=pin if not pin.is_empty() else quest_at
	trail.clear()
	if current_target.is_empty():return
	var obj=stations[current_target]
	label=obj.get_prompt()
	target_xy=xy(obj)
	distance=target_xy.distance_to(here)
	if distance<0.78:return
	var path=grid.get_id_path(open_cell(here),open_cell(target_xy))
	if path.is_empty():return
	var y=g.player.global_position.y+.115
	for cell in path:
		trail.append(Vector3(cell.x*STEP,y,cell.y*STEP))
	distance=0.0
	for i in range(1,trail.size()):distance+=trail[i].distance_to(trail[i-1])

func valid(id):
	return stations.has(id) and is_instance_valid(stations[id]) and stations[id].is_visible_in_tree()

func open_cell(pos):
	var cell=Vector2i((pos/STEP).round())
	var best=grid.region.position
	var distance_sq=INF
	for r in 9:
		for x in range(-r,r+1):
			for y in range(-r,r+1):
				var c=cell+Vector2i(x,y)
				if max(abs(x),abs(y))!=r:continue
				if grid.is_in_boundsv(c) and not grid.is_point_solid(c):
					var d=(Vector2(c)*STEP).distance_squared_to(pos)
					if d<distance_sq:
						best=c
						distance_sq=d
		if distance_sq<pow((r+.5)*STEP,2):break
	return best

func rebuild():
	grid=AStarGrid2D.new()
	var origin=xy(app.game.player)
	grid.region=Rect2i(Vector2i((origin/STEP).round())-Vector2i(175,175),Vector2i(351,351))
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	walls.clear()
	var y=app.game.player.global_position.y
	for c in owner_world.find_children("*","CollisionShape3D",true,false):
		if c.disabled or not c.shape is BoxShape3D or not c.get_parent() is StaticBody3D:continue
		var b=c.global_basis
		var wh=c.shape.size
		var ext=(b.x.abs()*wh.x+b.y.abs()*wh.y+b.z.abs()*wh.z)*.5
		if c.global_position.y+ext.y<=y+.09 or c.global_position.y-ext.y>y+1.68:continue
		var half=Vector2(ext.x,ext.z)
		var box=Rect2(xy(c)-half,2*half)
		walls.append(box)
		var lo=Vector2i(((box.position-Vector2(.34,.34))/STEP).ceil())
		var hi=Vector2i(((box.end+Vector2(.34,.34))/STEP).floor())
		var region=Rect2i(lo,hi-lo+Vector2i.ONE).intersection(grid.region)
		if region.has_area():grid.fill_solid_region(region,true)

func _draw():
	if not active_route or not app.playing() or not app.available():return
	var cam=app.game.camera
	for i in range(1,mini(42,trail.size())):
		var v=trail[i]
		if cam.is_position_behind(v):continue
		var p=cam.unproject_position(v)
		if p.y<106 or p.y>size.y-49 or p.x<12 or p.x>size.x-12:continue
		var active=fposmod(i-tick*4,8.0)<1.6
		draw_circle(p,5 if active else 3.6,Color("081322bb"))
		draw_circle(p,3.7 if active else 2.25,AMBER if active else Color("ffd18ac9"))
	if not pin.is_empty():
		panel(size.x-354,152,339,43,Color("081420ef"))
		txt("%dm   /   %s" % [roundi(distance),label],size.x-342,181,21,AMBER,HORIZONTAL_ALIGNMENT_LEFT,318)

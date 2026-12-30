extends Control
# Shared instruments and type for the Afterlight screens.
const INK = Color("08131e")
const PANEL = Color("102333")
const PALE = Color("f5f0dd")
const DIM = Color("a5bdc9")
const TEAL = Color("74e6d2")
const AMBER = Color("ffb264")
const STEEL = Color("375569")
const DANGER = Color("ff8468")
const BOLD = preload("res://assets/fonts/Rajdhani-Bold.ttf")
const MED = preload("res://assets/fonts/Rajdhani-SemiBold.ttf")
var app
var center = Vector2.ZERO
var tick = 0.0
var ms = 0.0

func fit():
	position = Vector2.ZERO
	size = get_viewport_rect().size
	center = ((size - Vector2(1280,720))*0.5).floor()
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS

func animate(delta):
	tick += delta
	ms += delta
	if ms > 0.033:
		ms = 0
		queue_redraw()

func plate(bg, edge, width=1, radius=7):
	var s = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	return s

func paint(b, accent=false, fs=24):
	var primary = AMBER if accent else Color("112739ee")
	var secondary = Color("ffd09a") if accent else Color("1a4051")
	var ink = INK if accent else PALE
	b.add_theme_stylebox_override("normal",plate(primary, AMBER if accent else STEEL))
	b.add_theme_stylebox_override("focus",plate(Color.TRANSPARENT,TEAL,2))
	b.add_theme_stylebox_override("hover",plate(secondary,PALE))
	b.add_theme_stylebox_override("pressed",plate(TEAL,TEAL))
	b.add_theme_stylebox_override("disabled",plate(Color("101e2b"),Color("223746")))
	b.add_theme_color_override("font_color",ink)
	b.add_theme_color_override("font_pressed_color",INK)
	b.add_theme_color_override("font_hover_color",ink)
	b.add_theme_color_override("font_focus_color",ink)
	b.add_theme_color_override("font_disabled_color",Color("7492a4"))
	b.add_theme_font_override("font",BOLD)
	b.add_theme_font_size_override("font_size",fs)

func btn(caption,x,y,w,h,action,accent=false,fs=24):
	var b = Button.new()
	b.text = caption
	paint(b,accent,fs)
	b.position = center + Vector2(x,y)
	b.size = Vector2(w,h)
	b.pressed.connect(action)
	add_child(b)
	return b

func block(body,x,y,w,h,fs=22,tint=PALE,head=false):
	var n = Label.new()
	n.position = center+Vector2(x,y)
	n.size = Vector2(w,h)
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.add_theme_color_override("font_color",tint)
	if head: n.add_theme_font_override("font",BOLD)
	n.add_theme_font_size_override("font_size",fs)
	n.text = body
	add_child(n)
	return n

func cut():
	for c in get_children():
		remove_child(c)
		c.queue_free()

func line(a,b,col=STEEL,thickness=1.0):
	draw_line(a,b,col,thickness,true)

func txt(s,x,y,fs=24,col=PALE,align=HORIZONTAL_ALIGNMENT_LEFT,w=-1.0,heavy=true):
	draw_string(BOLD if heavy else MED,Vector2(x,y),str(s),align,w,fs,col)

func panel(x,y,w,h,bg=PANEL,edge=STEEL):
	draw_style_box(plate(bg,edge),Rect2(x,y,w,h))

func backdrop():
	draw_rect(Rect2(Vector2.ZERO,size),Color("08131efc"))
	draw_set_transform(center)
	for x in range(-650,2050,32):
		line(Vector2(x,-180),Vector2(x,900),Color("1a46562c"))
	for y in range(-180,900,32):
		line(Vector2(-650,y),Vector2(2050,y),Color("1a46562c"))

func portrait(key,box):
	var area=app.face_rect(key)
	if not area.has_area(): return
	draw_texture_rect_region(app.faces,box,area)
	draw_rect(box,Color("c7e1db60"),false,1.5,true)

func pulse(x,y,col=AMBER,amount=21):
	for i in amount:
		var h = 3.0 + (1.0 + sin(0.55*i+tick*3))*4.0 + 11.0*pow(cos(i*5.25+tick),4)
		line(Vector2(x+5*i,y-h),Vector2(x+5*i,y+h),col,2)

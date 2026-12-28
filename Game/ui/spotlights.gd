extends "res://ui/ink.gd"

const Formation = preload("res://ui/formation.gd")
var desk
var clock := 0.0
var accent := GOLD
var strength := 0.0
var focus := -1.0
var flash := 0.0
var flash_color := GOLD


func setup(board) -> void:
	desk = board
	size = FULL.size
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func tick(dt:float) -> void:
	strength = maxf(0.0,strength-dt*1.9)
	flash = maxf(0.0,flash-dt*1.18)
	if not desk.app.profile.reduced:
		clock += dt
	queue_redraw()


func hit(x:float, color:Color) -> void:
	accent = color
	focus = x
	strength = 1.0


func _beam(p:Vector2,q:Vector2,w:float,color:Color,alpha:float) -> void:
	var points := PackedVector2Array([p-Vector2(13,0),p+Vector2(13,0),q+Vector2(w,0),q-Vector2(w,0)])
	var cols := PackedColorArray([Color(color,alpha),Color(color,alpha),Color(color,alpha*.35),Color(color,alpha*.35)])
	draw_polygon(points,cols)
	draw_circle(p,12,color,true,-1,true)


func _draw() -> void:
	draw_texture_rect(art("stage"),FULL,false)
	var bat: float = desk.pulse*2.0-1.0
	for i in 2:
		var source := Vector2(119 if i==0 else 1488,109)
		var dir := 1 if i==0 else -1
		var drift := sin(.83*clock+i*.8)*115
		_beam(source,Vector2(source.x+dir*(225+drift),513),113,PINK if i==0 else BLUE,.13+.035*bat)
	if desk.lead and not desk.ending:
		var start: Vector2 = desk.lead.center()
		var other: Vector2 = desk.stage[desk.lead.index].center()
		var alpha := clampf(1.0-absf(start.y-other.y)/126,.0,1.0)
		if alpha>0:
			var w: float = Formation.stage_width(desk.stage.size()+1)
			var holder := Rect2(start.x-w*.5-10,minf(start.y,other.y)-w*.63-12,other.x-start.x+w+20,absf(start.y-other.y)+w*1.26+25)
			round_box(holder.grow(4),Color(BLACK,alpha),25)
			round_box(holder,Color(desk.meter.colors[desk.show.table.side],alpha),22)
	if focus>=0 and strength>.02:
		var glow:float = .18*strength if desk.app.profile.reduced else .58*strength
		var p := Vector2(512 if focus < 800 else 1072,100)
		_beam(p,Vector2(focus,510),185,accent,glow)
		draw_set_transform(Vector2(focus,495),0,Vector2(1.0,.136))
		for i in 4:
			draw_circle(Vector2.ZERO,188-i*27,Color(accent,glow*.24),true,-1,true)
		draw_set_transform(Vector2.ZERO)
	if flash > .0:
		for j in 9:
			_beam(Vector2(800+(j-4)*181,0),Vector2(800+(j-4)*112,575),78, GOLD if j%2==0 else flash_color,.18*flash)
	for j in 10:
		var t := clock*.5 + float(j)*26.3
		var pos := Vector2(80+fposmod(1234.53*j+sin(t)*67,1450.0),125+fposmod(j*190.78+22*t,613.0))
		var b := pow(maxf(0.0,sin(2*t)),4)
		if b>.05:
			sparkle(pos,8.0*b,PAPER,.25,t*.1)

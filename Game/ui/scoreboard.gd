extends "res://ui/ink.gd"

var desk
var clock := 0.0
var scores := [0,0]
var shake := [0.0,0.0]
var meter := [0.0,0.0]
var colors := [PINK,MINT]
var actor := 0
var reaction := ["",""]
var lifetime := 0.0


func setup(board) -> void:
	size = FULL.size
	desk = board
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func reset() -> void:
	scores = desk.show.table.hearts.duplicate()
	actor = desk.show.table.side
	for i in 2:
		meter[i] = float(scores[i])/desk.db.rules.goal
		shake[i] = 0.0
	queue_redraw()


func react(who:int, length:float) -> void:
	reaction[who] = "_cheer"
	reaction[1-who] = "_whoa"
	lifetime = length
	queue_redraw()


func land(points: Array) -> void:
	for i in 2:
		if points[i] != scores[i]:
			shake[i] = 1.0
	if points[actor] >= desk.db.rules.goal:
		react(actor, 2.4)
	elif scores[1-actor]>points[1-actor]:
		react(actor,1.15)
	scores = points.duplicate()


func tick(dt:float) -> void:
	lifetime = maxf(lifetime-dt,0.0)
	for i in 2:
		meter[i] = lerpf(meter[i],float(scores[i])/desk.db.rules.goal, minf(1,dt*16))
		shake[i] = maxf(shake[i]-dt*4,0)
	if not desk.app.profile.reduced:
		clock += dt
	queue_redraw()


func target(i:int) -> Vector2:
	return Vector2(569 if i==0 else 894,61)


func _draw() -> void:
	var db = desk.db
	var names := [db.say("double" if desk.gig.spectating() else "you"), db.say(desk.show.table.rival)]
	var pics := ["player", db.rules.rivals[desk.show.table.rival].portrait]
	var beat: float = desk.pulse
	for i in 2:
		var left := i == 0
		var dir := 1 if left else -1
		var active := actor == i
		var color: Color = colors[i]
		var side := 355 if left else 1245
		var c := Vector2(side,79)
		var panel := Rect2(side if left else 802,32,443,92)
		var border := color if active else Color("#78647f")
		round_box(Rect2(panel.position+Vector2(0,5),panel.size),BLACK,21,3,BLACK)
		round_box(panel,Color("#1d102c"),21,4,border)
		var identity := Rect2(414 if left else 1068,39,118,53)
		line_text(names[i],identity,34,PAPER if active else FAINT)
		var gauge := Rect2(416 if left else 882,93,302,17)
		round_box(gauge,Color("#554064"),6)
		if meter[i]>.01:
			var prog := clampf(meter[i],0,1)*gauge.size.x
			var start := gauge.position.x if left else gauge.end.x-prog
			round_box(Rect2(start,gauge.position.y,maxf(prog,5),17),color,5)
		for j in range(1,16):
			var x := gauge.position.x+gauge.size.x*j/16.0
			draw_line(Vector2(x+1,91),Vector2(x-2,112),DARK,1.5,true)
		var hit := float(shake[i]) if not desk.app.profile.reduced else 0.0
		var icon_c := target(i)+Vector2(0,2)
		heart(icon_c,34+hit*9,color)
		line_text(str(scores[i]),Rect2(icon_c.x+21,31-4*hit,58,59),53+roundi(9*hit),PAPER,NUM)
		line_text("/ "+str(db.rules.goal),Rect2(icon_c.x+80,42,51,47),31,FAINT,NUM)
		if active:
			draw_circle(c,60+beat*3,Color(color,.32),true,-1,true)
		var id:String = pics[i]
		if lifetime > 0 and _art.has(id + reaction[i]):
			id += reaction[i]
		var r := (49.0 if active else 45.0)+(5.0 if lifetime>0.1 else 0.0)
		portrait(id,c,r,color if active else FAINT)
		if active:
			var px := c.x-dir*76
			polygon([px-dir*6,60,px+dir*12,78,px-dir*6,96],GOLD,3,DARK)
			sparkle(c+Vector2(-35*dir,-36),10+beat*3,GOLD)
	draw_circle(Vector2(800,80),64,BLACK,true,-1,true)
	draw_circle(Vector2(800,78),60,PAPER,true,-1,true)
	disc(Vector2(800,78),56,clock*.81,colors[actor])
	sparkle(Vector2(800,78),14,PAPER,.46,clock*.5,5)

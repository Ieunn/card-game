extends "res://ui/ink.gd"

var desk
var clock := 0.0
var scores := [0,0]
var shake := [0.0,0.0]
var remaining := [0,0]
var colors := [PINK,MINT]
var actor := 0
var reaction := ["",""]
var lifetime := 0.0
var baseline := 0
var count := 0
var finale := false
var record := false


func setup(board) -> void:
	size = FULL.size
	desk = board
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func reset() -> void:
	scores = desk.show.table.hearts.duplicate()
	actor = desk.show.table.side
	baseline = scores[actor]
	count = 0
	finale = false
	record = false
	for i in 2:
		remaining[i] = maxi(0,desk.db.rules.rounds-desk.show.table.played[i])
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
	count = points[actor]-baseline
	if count >= desk.db.tempo.encore and not finale:
		finale = true
		react(actor,2.3)
		desk.celebrate()
	elif points[actor] - scores[actor] >= 5:
		react(actor, 1.5)
	elif scores[1-actor]>points[1-actor]:
		react(actor,1.15)
	scores = points.duplicate()


func tick(dt:float) -> void:
	lifetime = maxf(lifetime-dt,0.0)
	for i in 2:
		shake[i] = maxf(shake[i]-dt*4,0)
	if not desk.app.profile.reduced:
		clock += dt
	queue_redraw()


func target(i:int) -> Vector2:
	return Vector2(519 if i==0 else 894,61)


func _draw() -> void:
	var db = desk.db
	var names := [db.say("you" if desk.gig.personal else "double"), db.say(desk.show.table.rival)]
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
		var identity := Rect2(415 if left else 1081,36,84 if left else 104,57)
		line_text(names[i],identity,33,PAPER if active else FAINT)
		var gauge := Rect2(420 if left else 884,94,296,16)
		var gap := 4.0 if db.rules.rounds<12 else 2.0
		var step: float = (gauge.size.x+gap)/db.rules.rounds
		var tilt := minf(step*.2,4.0)
		for j in db.rules.rounds:
			var x: float = gauge.position.x + (j if left else db.rules.rounds-1-j)*step
			var shade := color if j<remaining[i] else Color("#513c5c")
			slash(Rect2(x,94,step-gap,16),shade,tilt)
		var hit := float(shake[i]) if not desk.app.profile.reduced else 0.0
		var icon_c := target(i)+Vector2(0,1)
		heart(icon_c,33+hit*8,color)
		line_text(str(scores[i]),Rect2(icon_c.x+18,29-4*hit,76,61),53+roundi(8*hit),PAPER,NUM)
		var caption: String = db.say("over" if remaining[i]==0 else "last" if remaining[i]==1 else "left",{"n":remaining[i]})
		line_text(caption,Rect2(618 if left else 986,40,99 if left else 95,42),22,GOLD if remaining[i]==1 else FAINT,bold())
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
	draw_circle(Vector2(800,78),60,GOLD if record else PAPER,true,-1,true)
	disc(Vector2(800,78),56,clock*.81,colors[actor])
	if count<=0:
		sparkle(Vector2(800,78),14,PAPER,.46,clock*.5,5)
	else:
		var hit := 0.0 if desk.app.profile.reduced else float(shake[actor])
		var dye: Color = GOLD if finale else colors[actor]
		draw_circle(Vector2(800,78),38+hit*3,DARK,true,-1,true)
		draw_arc(Vector2(800,78),43,-PI/2,TAU*minf(1,float(count)/db.tempo.encore)-PI/2,45,dye,4.0,true)
		if record:
			sparkle(Vector2(757,38),13+beat*3,GOLD)
			sparkle(Vector2(843,118),16+beat*3,GOLD)
			line_text("+"+str(count),Rect2(758,40,84,72),57,GOLD,NUM,HORIZONTAL_ALIGNMENT_CENTER,4)
		else:
			line_text("+"+str(count),Rect2(763,42-hit*3,74,69),47+roundi(7*hit),dye,NUM)

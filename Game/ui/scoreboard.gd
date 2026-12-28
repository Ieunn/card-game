extends "res://ui/ink.gd"

var desk
var scores := [0, 0]
var colors := [PINK, MINT]
var shake := [0.0, 0.0]
var actor := 0
var clock := 0.0
var reaction := ["", ""]
var lifetime := 0.0
var baseline := 0
var count := 0
var finale := false
var turn := -1


func setup(board) -> void:
	desk = board
	size = FULL.size
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func reset(t: Dictionary) -> void:
	scores = t.hearts.duplicate()
	baseline = t.base[t.side]
	actor = t.side
	count = scores[actor] - baseline
	turn = t.turn
	shake = [0.0, 0.0]
	finale = count >= desk.db.tempo.climax
	lifetime = 0.0
	queue_redraw()


func land(points: Array) -> void:
	for i in 2:
		if points[i] != scores[i]:
			shake[i] = 1.0
	count = points[actor] - baseline
	if count >= desk.db.tempo.climax and not finale:
		finale = true
		react(actor, 2.3)
		desk.celebrate()
	elif points[actor] - scores[actor] >= 5 or scores[1 - actor] > points[1 - actor]:
		react(actor, 1.24)
	scores = points.duplicate()


func react(who: int, length: float) -> void:
	reaction[who] = "_cheer"
	reaction[1 - who] = "_whoa"
	lifetime = length


func tick(dt: float) -> void:
	if not desk.app.profile.reduced:
		clock += dt
	for i in 2:
		shake[i] = maxf(0, shake[i] - dt * 4.7)
	lifetime = maxf(0, lifetime - dt)
	queue_redraw()


func target(i: int) -> Vector2:
	return Vector2(538 if i == 0 else 926, 59)


func face(i: int) -> Vector2:
	return Vector2(365 if i == 0 else 1235, 76)


func _draw() -> void:
	if not desk or desk.state.is_empty() or desk.opening():
		return
	var db = desk.db
	var t: Dictionary = desk.state
	var goal: int = db.rules.goal
	for i in 2:
		var active := actor == i
		var left := i == 0
		var tone: Color = colors[i]
		var panel := Rect2(365 if left else 790, 30, 445, 88)
		var edge: Color = tone if active else Color("#846484")
		round_box(Rect2(panel.position + Vector2(0, 5), panel.size), BLACK, 21)
		round_box(panel, Color("#1d102c"), 21, 4, edge)
		var base := Rect2(431 if left else 880, 93, 286, 11)
		slash(base, Color("#503657"), 4)
		var extent := base.size.x * clampf(float(scores[i]) / goal, 0, 1)
		if extent > 0:
			slash(Rect2(base.position.x if left else base.end.x - extent, 93, extent, 11), tone, minf(extent * .3, 4))
		var hero: String = t.leads[i]
		var name_rect := Rect2(428 if left else 1077, 36, 82 if left else 93, 54)
		line_text(db.say(hero), name_rect, 32, PAPER if active else FAINT)
		var hit: float = 0.0 if desk.app.profile.reduced else shake[i]
		var c := target(i)
		heart(c + Vector2(0, 3), 33 + hit * 7, tone)
		line_text(str(scores[i]), Rect2(c.x + 21, 27 - hit * 4, 68, 62), 54 + int(8 * hit), PAPER, NUM)
		line_text("/ " + str(goal), Rect2(c.x + 93, 42, 64, 44), 31, FAINT, NUM, HORIZONTAL_ALIGNMENT_LEFT)
		var pic: String = db.portrait_of(hero, t.looks[i])
		if lifetime > 0 and _art.has(pic + reaction[i]):
			pic += reaction[i]
		var pos := face(i)
		if active:
			draw_circle(pos, 60 + desk.pulse * 3, Color(tone, .32), true, -1, true)
		portrait(pic, pos, 49 + hit * 4 if active else 45, tone if active else FAINT)
		if active:
			var dir := 1 if left else -1
			var x := pos.x - dir * 76
			polygon([x - dir * 6, 61, x + dir * 11, 77, x - dir * 6, 93], GOLD, 3, DARK)
	var center := Vector2(800, 75)
	draw_circle(center + Vector2(0, 4), 62, BLACK, true, -1, true)
	draw_circle(center, 58, GOLD if finale else PAPER, true, -1, true)
	disc(center, 54, clock * .86, colors[actor])
	if count > 0:
		draw_circle(center, 36, DARK, true, -1, true)
		draw_arc(
			center,
			42,
			-PI * .5,
			TAU * minf(1.0, float(count) / desk.db.tempo.climax) - PI * .5,
			50,
			GOLD if finale else colors[actor],
			4,
			true
		)
		line_text("+" + str(count), Rect2(767, 38, 66, 68), 46, GOLD if finale else PAPER, NUM)
	else:
		pict("mic", center, 17, PAPER)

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
var handoff := 0.0
var chord := 0.0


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
	if turn != t.turn:
		handoff = .63
	turn = t.turn
	shake = [0.0, 0.0]
	finale = count >= desk.db.tempo.climax
	lifetime = 0.0
	chord = 0.0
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
	if points[actor] >= desk.db.rules.goal and scores[actor] < desk.db.rules.goal:
		chord = 1
		desk.effects.burst(target(actor), GOLD, true)
		desk.app.sound.fx("drum", -3, 1.06)
		react(actor, 1.25)
	scores = points.duplicate()


func react(who: int, length: float) -> void:
	reaction[who] = "_cheer"
	reaction[1 - who] = "_whoa"
	lifetime = length


func tick(dt: float) -> void:
	if not desk.app.profile.reduced:
		clock += dt
	for i in 2:
		shake[i] = maxf(0, shake[i] - dt * 3.7)
	lifetime = maxf(0, lifetime - dt)
	handoff = maxf(0, handoff - dt)
	chord = maxf(0, chord - dt * 1.37)
	queue_redraw()


func target(i: int) -> Vector2:
	return Vector2(534 if i == 0 else 912, 61)


func face(i: int) -> Vector2:
	return Vector2(351 if i == 0 else 1249, 74)


func _draw() -> void:
	if not desk or desk.state.is_empty() or desk.opening():
		return
	for i in 2:
		_channel(i)
	_center_disc()


func _channel(i: int) -> void:
	var db = desk.db
	var t: Dictionary = desk.state
	var goal: int = db.rules.goal
	var active := actor == i
	var left := i == 0
	var tone: Color = colors[i]
	var muted := Color("#775872")
	var edge: Color = tone if active else muted
	var fill := clampf(float(scores[i]) / goal, 0, 1)
	var hit: float = 0.0 if desk.app.profile.reduced else shake[i]
	var punch := sin(hit * PI)
	var at := Vector2(555 if left else 1045, 71)
	draw_set_transform(at, -.026 if left else .026)
	brush(Rect2(-256, -52, 512, 122), edge, "streak")
	brush(Rect2(-252, -56, 504, 119), BLACK, "paint")
	draw_set_transform(Vector2.ZERO)
	var hero: String = t.leads[i]
	var name_box := Rect2(417 if left else 1080, 32, 99, 61)
	line_text(db.say(hero), name_box, 32, PAPER if active else FAINT)
	var c := target(i)
	var col: Color = GOLD if fill >= 1 else tone
	if hit > 0:
		impact(c, Vector2(56, 54) * punch, col, 10, hit * 1.8)
		draw_arc(c, 22 + (1 - hit) * 30, -1.8, 2.26, 40, Color(tone, hit), 3.7, true)
	heart(c, 35 + 13 * punch, col, 2, BLACK)
	var anchor := c + Vector2(60, -1)
	var punch_scale := 1.0 + .27 * punch
	draw_set_transform(anchor + Vector2(0, -6 * punch), -.07 * punch, Vector2.ONE * punch_scale)
	line_text(
		str(scores[i]),
		Rect2(-41, -40, 82, 78),
		64,
		GOLD if fill >= 1 else Color.WHITE,
		NUM,
		HORIZONTAL_ALIGNMENT_CENTER,
		5,
		BLACK
	)
	draw_set_transform(Vector2.ZERO)
	line_text(
		"/ " + str(goal), Rect2(c.x + 106, 40, 64, 55), 34, PAPER if active else FAINT, NUM, HORIZONTAL_ALIGNMENT_LEFT
	)
	_output(i, fill, punch, tone)
	var pic: String = db.portrait_of(hero, t.looks[i])
	if lifetime > 0 and _art.has(pic + reaction[i]):
		pic += reaction[i]
	var pos := face(i)
	if active:
		var tap: float = desk.pulse
		var enter: float = 0 if desk.app.profile.reduced else handoff / .63
		impact(pos, Vector2(86, 76) * (1.0 + .13 * tap + .22 * enter), tone, 12, .06)
		if enter > 0:
			draw_arc(pos, 62 + (1 - enter) * 42, 0, TAU, 49, Color(GOLD, enter), 3.6, true)
		if chord > 0 and not desk.app.profile.reduced:
			impact(pos, Vector2(140, 125) * sin(PI * chord), GOLD, 9)
	portrait(pic, pos, 51 + punch * 5 if active else 45, tone if active else FAINT)
	if active:
		var side := -1 if left else 1
		var arrow := pos + Vector2(side * (85 + 4 * desk.pulse), 0)
		var x := arrow.x
		polygon([x + side * 14, 58, x - side * 10, 74, x + side * 10, 91], GOLD, 3, BLACK)


func _output(i: int, fill: float, pulse: float, tone: Color) -> void:
	var span := 16
	var reverse := i == 1
	for j in span:
		var x := 1169 - j * 18.0 if reverse else 417 + j * 18.0
		var portion := clampf(fill * span - j, 0, 1)
		var h := 8.0 + absf(cos(j * 1.15)) * (3.8 + 9.0 * pulse) * portion
		var slot := Rect2(x, 103 - h * .5, 16, h)
		slash(slot, Color("#4b354a"), 3.0)
		if portion > 0:
			var led := Rect2(slot.position, Vector2(maxf(3, 16 * portion), h))
			if reverse:
				led.position.x += 16 - led.size.x
			slash(led, GOLD if j >= span - 2 else tone, minf(led.size.x * .4, 3.0))


func _center_disc() -> void:
	var c := Vector2(800, 72)
	var hit: float = 0 if desk.app.profile.reduced else shake[actor]
	var tone: Color = GOLD if finale else colors[actor]
	var power := clampf(float(count) / desk.db.tempo.climax, 0, 1)
	if finale:
		var surge: float = 1.0 + .06 * desk.pulse + .26 * hit
		impact(c, Vector2(109, 76) * surge, PINK, 12, clock * .42)
		impact(c, Vector2(93, 72) * surge, GOLD, 10, -clock * .58)
	vinyl_shadow(c, 55, tone)
	disc(c, 53, clock * 1.5, tone)
	if count > 0:
		draw_circle(c, 38, BLACK, true, -1, true)
		draw_arc(c, 45, -PI * .5, TAU * power - PI * .5, 48, tone, 4.3, true)
		line_text(
			"+" + str(count),
			Rect2(761, 34 - 5 * hit, 79, 73),
			47 + int(hit * 13),
			GOLD if finale else Color.WHITE,
			NUM,
			HORIZONTAL_ALIGNMENT_CENTER,
			3,
			BLACK
		)
	else:
		pict("mic", c, 18, BLACK)

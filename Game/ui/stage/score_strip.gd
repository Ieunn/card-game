extends "res://ui/shared/ink.gd"

# Score labels and meters only change on scoring, turn changes and localization.
var meter


func _init(board) -> void:
	meter = board
	db = board.db
	show_behind_parent = true
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	if meter.desk.opening():
		return
	for i in 2:
		_channel(i)


func _channel(i: int) -> void:
	var desk = meter.desk
	var t: Dictionary = desk.state
	var goal: int = db.rules.goal
	var active: bool = meter.actor == i
	var left := i == 0
	var tone: Color = meter.colors[i]
	var muted := Color("#775872")
	var edge: Color = tone if active else muted
	var fill := clampf(float(meter.scores[i]) / goal, 0, 1)
	var hit: float = 0.0 if desk.app.prefs.reduced else meter.shake[i]
	var punch := sin(hit * PI)
	var at := Vector2(555 if left else 1045, 71)
	draw_set_transform(at, -.026 if left else .026)
	brush(Rect2(-256, -52, 512, 122), edge, "streak")
	brush(Rect2(-252, -56, 504, 119), BLACK, "paint")
	draw_set_transform(Vector2.ZERO)
	var hero: String = t.leads[i]
	var name_box := Rect2(417 if left else 1080, 32, 99, 61)
	line_text(db.say(hero), name_box, 32, PAPER if active else FAINT)
	var c: Vector2 = meter.target(i)
	var col: Color = GOLD if fill >= 1 else tone
	if hit > 0:
		impact(c, Vector2(56, 54) * punch, col, 10, hit * 1.8)
		draw_arc(c, 22 + (1 - hit) * 30, -1.8, 2.26, 40, Color(tone, hit), 3.7, true)
	heart(c, 35 + 13 * punch, col, 2, BLACK)
	var anchor := c + Vector2(60, -1)
	var punch_scale := 1.0 + .27 * punch
	draw_set_transform(anchor + Vector2(0, -6 * punch), -.07 * punch, Vector2.ONE * punch_scale)
	line_text(
		str(meter.scores[i]),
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

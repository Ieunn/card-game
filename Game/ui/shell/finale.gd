extends "res://ui/shared/panel.gd"

var kind := ""
var immediate := false
var time := 0.0
var table: Dictionary
var won := false
var heading := ""
var note := ""
var cover := ""
var still := false
var punched := false
var rush := false
var ribbons := []


static func result_word(t: Dictionary, goal: int, tempo: Dictionary) -> String:
	if t.winner < 0:
		return "expired"
	if t.winner != 0:
		return "loss"
	if t.hearts[0] >= goal:
		if t.base[1] >= goal - tempo.clutch_margin and t.base[0] < t.base[1]:
			return "win.final"
		if t.hearts[0] - t.base[0] >= tempo.big_finish:
			return "win.loud"
	return "victory"


func build(key: String) -> void:
	kind = key
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	table = app.gig.table
	still = app.prefs.reduced
	won = table.winner == 0
	var word := result_word(table, db.rules.goal, db.tempo)
	rush = word in ["win.loud", "win.final"]
	heading = db.say("graduation" if key == "graduation" else word)
	if key == "live_end" and app.gig.cause != "score":
		var why: String = app.gig.cause
		if why in ["left", "timeout", "resign"]:
			why += ".you" if table.winner == 1 else ".them"
		note = db.say("net." + why)
	if app.gig.spectating():
		heading = db.say("winner", {"name": db.say(table.leads[table.winner])})
		won = true
	var front := maxi(0, table.winner)
	var artist: String = db.rules.leads[table.leads[front]].portrait
	var look: String = db.portrait_of(table.leads[front], table.looks[front])
	cover = look + "_live" if db.cache.images.has(look + "_live") else artist + "_live"
	if not db.cache.images.has(cover):
		cover = look
	if not won:
		cover = "crash"
	if not immediate:
		app.sound.fx("swipe", -1, .92 if won else .76)
		app.sound.fx("crowd", -2 if won else -7)
		if still:
			_hit()
	if still or immediate:
		time = 1.5
		punched = true
	elif won:
		_scatter()
	if kind == "graduation":
		btn("graduate", Rect2(929, 661, 407, 91), db.say("graduate"), "parade", GOLD, "mic", 41, -3)
	else:
		var paired: bool = app.gig.session.HasBands
		if paired:
			btn("show.decks", Rect2(830, 654, 245, 72), db.say("show.decks"), "ticket", PAPER, "collection", 31, -3)
		var x := 1101 if paired else 936
		btn(
			"online.again" if kind == "live_end" else "again",
			Rect2(x, 634, 365, 92),
			db.say("again"),
			"parade",
			GOLD,
			"mic",
			43,
			-3
		)
		btn("menu", Rect2(998, 770, 279, 65), db.say("menu"), "tag", BLACK, "back", 30, -3)
	if not still and not immediate:
		var i := 0
		for b in actions.values():
			b.visible = false
			b.position.y += 42
			var motion: Tween = b.create_tween()
			motion.tween_interval(.43 + i * .043)
			motion.tween_callback(b.show)
			motion.tween_property(b, "position:y", b.position.y - 42, .24).set_trans(Tween.TRANS_BACK).set_ease(
				Tween.EASE_OUT
			)
			i += 1


func _hit() -> void:
	punched = true
	app.sound.fx("fanfare" if won else "miss", -1.7)
	if rush:
		app.sound.fx("guitar", -5, 1.075)


func _scatter() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = table.turn * 721 + table.hearts[0] * 17 + table.hearts[1]
	for i in 136 if rush else 93:
		var x := 63 if i % 2 == 0 else 1537
		var angle := r.randf_range(-1.71, -.52)
		var velocity := Vector2.from_angle(angle) * r.randf_range(600, 1370)
		if i % 2 == 1:
			velocity.x *= -1
		ribbons.append(
			{
				"v": velocity,
				"origin": Vector2(x, 851),
				"lag": r.randf_range(.18, .54),
				"spin": r.randf_range(-12, 12),
				"width": r.randf_range(6, 14)
			}
		)


func _process(delta: float) -> void:
	if still or time > 5.0:
		return
	time += minf(delta, .10)
	if not punched and time >= .23:
		_hit()
	queue_redraw()


func _draw() -> void:
	var beat := sin(PI * clampf((time - .17) / .30, 0, 1))
	var life := minf(time / .20, 1.0)
	var kick := 0.0 if still else beat
	var ink := Color("#f0245b") if won else Color("#5144ae")
	var light := GOLD if won else Color("#76e4ec")
	var canvas := Vector2(394, 445)
	draw_texture_rect(art("backstage"), FULL, false, Color(.60, .53, .73, life))
	draw_rect(FULL, Color("#080514", life * .42))
	var progress := 1.0 - pow(1.0 - clampf(time / .26, 0, 1), 3)
	var slide := -1170.0 * (1.0 - progress)
	draw_set_transform(Vector2(slide, 0), 0)
	var paper := PackedVector2Array([Vector2.ZERO, Vector2(895, 0), Vector2(504, 900), Vector2(0, 900)])
	draw_colored_polygon(paper, ink)
	for i in 25:
		var axis := Vector2.from_angle(i * TAU / 25.0 - .12)
		var normal := axis.orthogonal()
		var tip := canvas + axis * (658 + sin(i * 10.4) * 96 + kick * 90)
		var width := 22 + absf(sin(i * 4.51)) * 69
		var ray := PackedVector2Array([canvas + axis * 90, tip + normal * width, tip - normal * width])
		for fragment in Geometry2D.intersect_polygons(paper, ray):
			draw_colored_polygon(fragment, Color(light, .41 if won else .16))
	impact(canvas, Vector2(590, 534), BLACK, 18, -.011)
	impact(canvas, Vector2(560 + kick * 85, 494 + kick * 85), light, 18, -.011)
	disc(canvas, 312, .75, ink)
	for i in range(5):
		draw_arc(canvas, 331 + i * 11, i * 1.4, i * 1.4 + 1.33, 45, BLACK, 5, true)
	draw_set_transform(Vector2(886 + slide, -89), .41)
	brush(Rect2(-31, -216, 116, 1473), PAPER, "swipe")
	brush(Rect2(3, -231, 107, 1492), BLACK)
	draw_set_transform(Vector2.ZERO)
	if time < .07:
		return
	_artist(canvas, kick)
	_headline(light, ink, kick)
	if time > .31:
		_score()
	if won and not ribbons.is_empty():
		_confetti()


func _artist(at: Vector2, kick: float) -> void:
	var land := clampf((time - .055) / .28, 0, 1)
	var entry := 1 - pow(1 - land, 3)
	var size_factor := 1.0 + .077 * kick
	var peak := -7 * sin(minf(time, PI) * 4) if not still and not immediate else 0.0
	var pos := at + Vector2(-610 * (1 - entry), peak + 56 * (1 - entry))
	draw_set_transform(pos, (-.055 if won else .038) - .42 * (1 - entry), Vector2.ONE * size_factor)
	var side := 662.0 if won else 541.0
	var rect := Rect2(-side / 2, -side / 2, side, side)
	draw_texture_rect(art(cover), Rect2(rect.position + Vector2(8, 16), rect.size), false, Color("#190d29"))
	draw_texture_rect(art(cover), rect, false)
	for i in 7:
		var a := i * TAU / 7.0 + .26
		var p := Vector2.from_angle(a) * 339
		var k := 1.0 if still else .8 + .3 * sin(time * 4 + i * 7)
		sparkle(p, k * (18 if won else 11), PAPER, .17, a)
	draw_set_transform(Vector2.ZERO)


func _headline(light: Color, ink: Color, kick: float) -> void:
	var delta := clampf((time - .13) / .19, 0, 1)
	var angle := -.06 if won else .038
	var center := Vector2(1117 + 674 * (1.0 - delta), 236 - 22 * kick)
	draw_set_transform(center, angle, Vector2.ONE * (1.0 + kick * .11))
	brush(Rect2(-354, -89, 709, 251), ink, "streak")
	brush(Rect2(-297, 99, 573, 39), light, "swipe")
	var box := Rect2(-352, -168, 706, 336)
	if db.lettering.has(heading):
		lettering(heading, box, Color.WHITE, 333, 18)
	else:
		line_text(
			heading, box, 163, Color.WHITE, NUM if db.locale == "en" else FACE, HORIZONTAL_ALIGNMENT_CENTER, 19, BLACK
		)
	draw_set_transform(Vector2.ZERO)


func _score() -> void:
	var enter := clampf((time - .31) / .25, 0, 1)
	var ratio := 1 - pow(1.0 - enter, 3)
	draw_set_transform(Vector2(1130, 483 + 51 * (1 - ratio)), -.047)
	brush(Rect2(-381, -70, 764, 153), BLACK, "swipe")
	for i in 2:
		var x := -199 if i == 0 else 202
		var color := PINK if i == 0 else MINT
		var face: String = db.portrait_of(table.leads[i], table.looks[i])
		if db.cache.images.has(face + "_cheer") and i == table.winner:
			face += "_cheer"
		portrait(face, Vector2(x - 84, 0), 53, color)
		line_text(
			str(roundi(table.hearts[i] * ratio)),
			Rect2(x - 4, -74, 144, 141),
			115,
			GOLD if i == table.winner else PAPER,
			NUM
		)
	line_text("/", Rect2(-56, -73, 105, 141), 95, FAINT, NUM)
	if note != "":
		line_text(note, Rect2(-320, 79, 640, 51), 27, PAPER, BODY, HORIZONTAL_ALIGNMENT_CENTER, 6)
	draw_set_transform(Vector2.ZERO)


func _confetti() -> void:
	for i in ribbons.size():
		var p: Dictionary = ribbons[i]
		var t: float = time - p.lag
		if t < 0:
			continue
		var c: Vector2 = p.origin + p.v * t + Vector2.DOWN * t * t * 510.0
		if c.y > 921 or c.y < -60 or c.x < -22 or c.x > 1620:
			continue
		if t > .49 and c.x > 755 and c.x < 1470 and c.y > 113 and c.y < 822:
			continue
		var color: Color = [MINT, PINK, PAPER, GOLD, BLUE][i % 5]
		var d: Vector2 = Vector2.from_angle(p.spin * t) * p.width
		draw_line(c - d * .79, c + d * .93, color, p.width * (.28 + .53 * absf(sin(t * p.spin))), true)

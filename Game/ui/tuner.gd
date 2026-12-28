extends "res://ui/ink.gd"

const CENTER := Vector2(800, 435)
const SLOT := Vector2(0, 32)
var app
var db
var age := 0.0
var rolling := 0.0
var click := 0.0
var distance := 0.0
var speed := 0.0
var braking := false
var elapsed := 0.0
var brake_at := 0.0
var land_at := 0
var locked := false
var completed := false
var rival := ""
var lead := ""
var covers := []
var quiet := false
var started := 0
var brake: float
var reveal: float


func setup(root) -> void:
	app = root
	db = root.db
	brake = minf(db.tempo.tune_brake, 1.5)
	reveal = minf(db.tempo.tune_hold, 1.5)
	size = FULL.size
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	quiet = app.profile.reduced
	started = Time.get_ticks_msec()
	for id in db.cards:
		if not db.cards[id].has("value"):
			covers.append(db.cards[id].art)
	if covers.is_empty():
		covers.append("player")
	app.sound.fx("vinyl", -6, 1.09)


func tune(t: Dictionary) -> void:
	if braking:
		return
	braking = true
	lead = db.say(t.leads[1])
	rival = db.portrait_of(t.leads[1], t.looks[1])
	brake_at = distance
	land_at = ceili(distance) + 4
	if quiet:
		_lock()
	else:
		app.sound.fx("swipe", -2, 1.21)


func _lock() -> void:
	locked = true
	distance = land_at
	app.sound.fx("reveal", 2, 1.0)
	app.sound.fx("beat", 0, 1.21)


func _process(delta: float) -> void:
	var step := minf(.1, delta)
	age += step
	click = maxf(0, click - step * 7.0)
	var before := roundi(distance)
	if braking:
		elapsed += step
		if not locked:
			var ratio := clampf(elapsed / brake, 0, 1)
			distance = lerpf(brake_at, float(land_at), 1.0 - pow(1 - ratio, 2.33))
			if ratio >= 1.0:
				_lock()
		if elapsed >= (.24 if quiet else brake + reveal):
			completed = true
	elif app.link.state == "waiting":
		rolling += step
		if not quiet:
			var cycle := fposmod(rolling, 3.75)
			var sweep := 1.0 - smoothstep(1.18, 3.13, cycle) + smoothstep(3.13, 3.75, cycle)
			speed = lerpf(speed, 1.5 + 6.3 * sweep, 1.0 - exp(-step * 8))
			distance += speed * step
	elif not quiet:
		speed = lerpf(speed, 0, 1 - exp(-step * 9))
		distance += speed * step
	if not locked and roundi(distance) != before:
		click = 1.0
		app.sound.fx("tick", -9 if rolling < 8 else -16, 1.08 if braking else .81 + speed * .04)
	queue_redraw()


func _draw() -> void:
	var seeking: bool = app.link.state == "waiting" or braking
	var accent := GOLD if locked else MINT if seeking else PINK
	var beat: float = .0 if quiet else app.sound.beat()
	var t := 0.0 if quiet else age
	var pulse := clampf((elapsed - brake) / .37, 0, 1)
	var kick := 0.0 if quiet else sin(pulse * PI)
	var arrival := 1.0 if quiet else clampf(age / .39, 0, 1)
	var bounce := .80 + .20 * arrival + .08 * sin(arrival * PI)
	var rot := .0 if quiet else -.032 + .011 * sin(t * 2.6) + .027 * kick
	var at := CENTER + Vector2(0, 135 * pow(1 - arrival, 3))
	draw_set_transform(at, rot, Vector2.ONE * bounce)
	impact(Vector2(0, 56), Vector2(1033, 429), Color("#be1248") if not locked else PINK, 20, -.115)
	impact(Vector2(0, 57), Vector2(942, 377), Color("#ff7345") if not locked else GOLD, 18, -.061)
	if locked:
		impact(Vector2(0, 47), Vector2(997 + 265 * kick, 432 + 66 * kick), GOLD, 24, .07)
	var rect := Rect2(-608, -265, 1216, 530)
	draw_texture_rect(art("airwave"), Rect2(rect.position + Vector2(9, 18), rect.size), false, BLACK)
	draw_texture_rect(art("airwave"), rect, false)
	for side in [-1, 1]:
		var c := Vector2(453 * side, 61)
		var amplitude := (.28 + .72 * beat + .25 * click) if seeking else .12
		for i in 3:
			var r := 56.0 + 16 * i + amplitude * 11.0
			draw_arc(c, r, 0, TAU, 72, Color(accent, amplitude * (.73 - i * .19)), 3.2, true)
		if seeking:
			for j in 3:
				var axis := Vector2(side, 0).rotated((j - 1) * .32)
				var reach := 188.0 + amplitude * (27 + 13 * int(j == 1))
				var tip := c + axis * reach
				var start := c + axis * (157.0 + j * 2)
				var thick := axis.orthogonal() * 5.6
				draw_colored_polygon(PackedVector2Array([start - thick, tip, start + thick]), PAPER)
	if seeking:
		_window(accent, kick)
	else:
		_signal(accent, t)
	draw_set_transform(Vector2.ZERO)
	var step: String = app.link.state
	if not locked:
		var msg: String = db.say("net.waiting" if seeking else "net." + step)
		draw_set_transform(Vector2(800, 93), -.043)
		brush(Rect2(-234, -51, 475, 109), BLACK, "streak")
		line_text(msg, Rect2(-200, -46, 400, 87), 55, PAPER, FACE, HORIZONTAL_ALIGNMENT_CENTER, 4)
	else:
		draw_set_transform(Vector2(800, 93), -.05, Vector2.ONE * (1 + .13 * kick))
		brush(Rect2(-201, -50, 406, 103), GOLD, "streak")
		line_text(lead, Rect2(-174, -44, 348, 84), 57, BLACK)
	draw_set_transform(Vector2.ZERO)


func _window(accent: Color, kick: float) -> void:
	var reel := roundi(distance)
	for i in range(reel - 3, reel + 4):
		var delta := i - distance
		var fade := clampf(1.0 - absf(delta) * .36, 0.0, 1.0)
		if fade < .08:
			continue
		var x := tanh(delta * .51) * 258.0
		var center := SLOT + Vector2(x, 0)
		var emphasis := maxf(0, 1 - absf(delta))
		var size := 31.0 + 25.0 * fade + emphasis * 8.0 + kick * 7.0
		var picked := braking and i == land_at
		if locked and not picked:
			continue
		if picked:
			if locked:
				impact(center, Vector2(147 + 28 * kick, 118), PINK, 14, -.1)
			portrait(rival, center, size + 5, GOLD)
		else:
			var art_id: String = covers[posmod(i, covers.size())]
			disc(center, size + 1, distance, PINK)
			portrait(art_id, center, size * .86, accent if absf(delta) < .5 else FAINT)
			draw_circle(center, size + 5, Color(BLACK, .88 * (1 - emphasis)), true, -1, true)
	for i in [-1, 1]:
		var edge := SLOT + Vector2(0, i * (95 + click * 5))
		polygon([-17, edge.y, 17, edge.y, 0, edge.y - i * (20 + click * 5)], accent, 3, BLACK)
		draw_line(Vector2(i * 79, -58), Vector2(i * 79, -22), accent, 4, true)
		draw_line(Vector2(i * 79, 86), Vector2(i * 79, 121), accent, 4, true)
		for j in 18:
			var x: int = i * (91 + j * 11)
			var length: float = (10 if (j % 4) == 0 else 5) + click * 2
			draw_line(Vector2(x, -58), Vector2(x, -58 + length), Color(accent, .7), 2, true)
	if locked:
		_signal(accent, 0.0 if quiet else age, 113)
	else:
		var seconds := maxi(0, floori((Time.get_ticks_msec() - started) / 1000.0))
		line_text("%02d:%02d" % [floori(seconds / 60.0), seconds % 60], Rect2(160, 84, 135, 47), 31, PAPER, NUM)


func _signal(tint: Color, t: float, skip := .0) -> void:
	for i in range(-27, 28):
		var x := i * 10.0
		if absf(x) < skip:
			continue
		var amplitude := absf(sin(i * .29 + t * 6.0) * cos(i * .6 - t * 3.5))
		var y := 4 + (36.0 if skip > 0 else 14.0) * amplitude
		draw_line(SLOT + Vector2(x, -y), SLOT + Vector2(x, y), tint, 5, true)

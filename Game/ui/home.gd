extends "res://ui/panel.gd"

var elapsed := 0.0
var time := 0.0
var aim := Vector2.ZERO
var mouse := Vector2.ZERO
var logo: TextureRect
var cat: TextureRect
var stuck := false


func build() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = MOUSE_FILTER_PASS
	if app.profile.reduced:
		elapsed = 2
	cat = _piece("tourLead", Vector2(862, 862), Vector2(1146, 458))
	if db.locale == "zh_CN":
		logo = _piece("tourLogo", Vector2(737, 286), Vector2(429, 207))
	var online = btn("online", Rect2(129, 365, 497, 94), db.say("online"), "parade", GOLD, "mic", 48, -2.5)
	var train = btn("training", Rect2(106, 483, 490, 80), db.say("training"), "parade", PAPER, "play", 41, -2.5)
	var group = btn("collection", Rect2(86, 586, 489, 78), db.say("collection"), "parade", MINT, "collection", 40, -2.5)
	var store = btn("store", Rect2(81, 692, 211, 63), db.say("store"), "ticket", PAPER, "disc", 30, -2.5)
	var look = btn("watch", Rect2(311, 682, 222, 63), db.say("watch"), "ticket", PAPER, "watch", 30, -2.5)
	var seq := [online, train, group, store, look]
	if not app.profile.reduced:
		for i in seq.size():
			var b = seq[i]
			var x: float = b.position.x
			b.position.x -= 850
			(
				b
				. create_tween()
				. tween_property(b, "position:x", x, .29)
				. set_delay(.08 + i * .048)
				. set_trans(Tween.TRANS_BACK)
				. set_ease(Tween.EASE_OUT)
			)
	circle("exit", Vector2(56, 846), "exit", "exit", 51)
	circle(
		"mute", Vector2(1440, 63), "silent" if app.profile.muted else "vol", "unmute" if app.profile.muted else "mute"
	)
	circle("settings", Vector2(1522, 63), "settings", "settings")


func _piece(key: String, extent: Vector2, at: Vector2) -> TextureRect:
	var obj := TextureRect.new()
	obj.texture = art(key)
	obj.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	obj.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	obj.size = extent
	obj.position = at - extent / 2
	obj.pivot_offset = extent / 2
	obj.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(obj)
	return obj


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		mouse = (e.position - Vector2(800, 450)) / 800.0


func _process(delta: float) -> void:
	if app.overlay:
		return
	var old := stuck
	stuck = app.profile.reduced
	if not stuck:
		time += delta
	elapsed += delta
	aim = aim.lerp(Vector2.ZERO if stuck else mouse, 1.0 - exp(-delta * 7))
	var kick: float = 0.0 if stuck else app.sound.beat()
	var entry := clampf(elapsed / .46, 0.0, 1.0)
	var land: float = 1 - pow(1 - entry, 3)
	cat.position = Vector2(711, 18) + Vector2((1 - land) * 620, sin(time * 3.2) * 8.0 - kick * 3) + aim * 17.0
	cat.rotation = -.035 + .013 * sin(time * 2.2) - .22 * (1 - land)
	if logo:
		logo.position = Vector2(53, 59) - aim * 6.0
		var roll := clampf((elapsed - .055) / .35, 0.0, 1.0)
		logo.scale = Vector2.ONE * (.55 + .45 * roll + .115 * sin(roll * PI) + kick * .009)
		logo.rotation = -.022 * (1 - roll)
	if not stuck or old != stuck or elapsed < 2.5:
		queue_redraw()


func _draw() -> void:
	var kick: float = 0.0 if stuck else app.sound.beat()
	var red := Color("#fb324d")
	var yellow := Color("#ffe331")
	var core := Vector2(1123, 490) - aim * 21.0
	draw_rect(FULL, red)
	polygon([0, 0, 1170, 0, 810, 256, 0, 500], Color("#ff5835"))
	polygon([0, 744, 1600, 205, 1600, 900, 0, 900], Color("#d81255"))
	for row in 36:
		for col in 43:
			var x := col * 18.0 + 9 * (row % 2) - 4
			var y := 260 + row * 19.0
			var factor := clampf((y - .48 * x - 180) / 680, 0, 1)
			if factor > .05:
				draw_circle(Vector2(x, y), factor * 7.9, Color("#a20d4c66"), true, -1, true)
	for j in 32:
		var a: float = j * TAU / 32 + .056 * sin(j * 17)
		var ray := Vector2.from_angle(a)
		var half := ray.orthogonal() * (16 if j % 2 else 44)
		var end := core + ray * 1744
		draw_colored_polygon(
			PackedVector2Array([core + ray * 390, end + half, end - half]),
			Color("#ff9c46aa") if j % 4 else Color("#ffe475ab")
		)
	draw_circle(core, 518, yellow, true, -1, true)
	draw_circle(core, 492, BLACK, true, -1, true)
	disc(core, 476, time * .5, Color("#5fe7e6"))
	for i in 46:
		var a := time * .38 + i * TAU / 46.0
		draw_arc(core, 503 + kick * 3.2, a, a + .052, 6, DARK, 10, true)
	polygon([0, 0, 781, 0, 694, 54, 0, 321], DARK)
	polygon([0, 12, 436, 0, 0, 175], PAPER)
	polygon([0, 865, 715, 580, 462, 900, 0, 900], DARK)
	polygon([0, 846, 651, 615, 617, 646, 0, 881], MINT)
	polygon([48, 900, 440, 743, 227, 900], Color("#55204c"))
	for i in 8:
		var y := fposmod(time * 97.0 + i * 73, 601)
		var p := Vector2(1530 - y * .61, 745 - y)
		polygon([p.x, p.y, p.x + 56, p.y - 21, p.x + 62, p.y - 16, p.x + 5, p.y + 5], MINT)
	if db.locale != "zh_CN":
		draw_set_transform(Vector2(388, 190), -.1)
		line_text(db.say("logo.top"), Rect2(-306, -157, 612, 182), 125, PAPER, NUM, HORIZONTAL_ALIGNMENT_CENTER, 13)
		line_text(db.say("logo.bottom"), Rect2(-306, -59, 612, 208), 181, GOLD, NUM, HORIZONTAL_ALIGNMENT_CENTER, 15)
		draw_set_transform(Vector2.ZERO)
	for i in 6:
		var p: Vector2 = [
			Vector2(714, 344),
			Vector2(832, 154),
			Vector2(646, 770),
			Vector2(1370, 666),
			Vector2(1527, 350),
			Vector2(1344, 83)
		][i]
		sparkle(p, 18 + sin(time * 3.8 + i * 5.3) * 7.4, PAPER if i % 2 == 0 else GOLD, .21, time * .13 + i)

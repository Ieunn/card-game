extends "res://ui/panel.gd"

const WINDOW := 5
const CENTER := Vector2(507, 433)
const TITLE := Vector2(1096, 353)
var wardrobe
var items := []
var selected := 0
var time := 0.0
var slide := 0.0
var direction := 1
var sold := 0.0
var inspecting := -1
var sleeves := []


func build() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	wardrobe = app.profile.wardrobe
	items = wardrobe.catalog.keys()
	refresh()


func refresh() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	actions.clear()
	sleeves.clear()
	circle("back", Vector2(63, 62), "back", "back", 58)
	if items.is_empty():
		return
	var id: String = items[selected]
	var pack: Dictionary = wardrobe.catalog[id]
	var equipped: bool = wardrobe.worn.get(pack.type) == id
	var owned: bool = wardrobe.owned.has(id)
	var word := "wear.default" if equipped else "wear" if owned else "redeem"
	var caption: String = db.say(word, {"n": db.number(pack.price)})
	var buy = btn("pack:" + id, Rect2(908, 494, 387, 85), caption, "parade", PAPER if equipped else GOLD, "", 37, -3.8)
	buy.locked = not owned and wardrobe.tickets < pack.price
	var length := mini(items.size(), WINDOW)
	var first := clampi(selected - floori(WINDOW * .5), 0, items.size() - length)
	for j in length:
		var ix := first + j
		var c := Vector2(800 + (j - (length - 1) * .5) * 173, 805)
		var key: String = items[ix]
		var b = btn("select:" + key, Rect2(c - Vector2(75, 81), Vector2(150, 162)), "", "label")
		b.accessibility_name = db.say("pack." + key)
		sleeves.append({"key": key, "at": c, "button": b})
	if items.size() > WINDOW:
		circle("prev", Vector2(286, 805), "left", "prev", 56)
		circle("next", Vector2(1314, 805), "right", "next", 56)
	if pack.type == "outfit":
		for i in db.rules.leads.size():
			var lead: String = db.rules.leads.keys()[i]
			var c := TITLE + Vector2((i - (db.rules.leads.size() - 1) * .5) * 93, 287)
			var b = btn("look:" + str(i), Rect2(c - Vector2(40, 40), Vector2(80, 80)), "", "label")
			b.accessibility_name = db.say(lead)


func _activate(key: String) -> void:
	var action := key.get_slice(":", 0)
	var data := key.get_slice(":", 1)
	match action:
		"back":
			app.sound.fx("slap", -3)
			app.home()
		"prev", "next":
			change(posmod(selected + (1 if action == "next" else -1), items.size()))
		"select":
			change(items.find(data))
		"look":
			inspecting = -1 if inspecting == int(data) else int(data)
			app.sound.fx("flip", -4)
		"pack":
			if wardrobe.select(data):
				sold = 0 if app.profile.reduced else .62
				app.profile.save()
				app.sound.fx("claps", -6)
				app.sound.fx("slap", -2, .91)
				refresh()


func change(index: int) -> void:
	if index == selected or index < 0 or index >= items.size():
		return
	direction = signi(index - selected)
	slide = .33 if not app.profile.reduced else 0.0
	selected = index
	sold = 0
	inspecting = -1
	app.sound.fx("vinyl", -7, 1.2)
	refresh()


func _unhandled_input(e: InputEvent) -> void:
	if items.is_empty() or not e.is_pressed():
		return
	var n := 0
	if e is InputEventMouseButton:
		n = 1 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 0
	elif e is InputEventKey:
		n = 1 if e.keycode == KEY_RIGHT else -1 if e.keycode == KEY_LEFT else 0
	if n != 0:
		get_viewport().set_input_as_handled()
		change(posmod(selected + n, items.size()))


func _process(delta: float) -> void:
	if not app.profile.reduced:
		time += delta
	slide = maxf(0, slide - delta)
	sold = maxf(0, sold - delta)
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(art("recordshop"), FULL, false)
	page_title(db.say("store"))
	_wallet()
	if items.is_empty():
		return
	var id: String = items[selected]
	var pack: Dictionary = wardrobe.catalog[id]
	var tint := Color(pack.accent)
	var x := pow(slide / .33, 2.0)
	var center := CENTER + Vector2(208 * x * direction, 17 * x + sin(1.7 * time) * 5)
	draw_set_transform(Vector2(center.x + 55, 713), -.03, Vector2(1, .117))
	draw_circle(Vector2.ZERO, 316, Color("#0c06109a"), true, -1, true)
	draw_set_transform(Vector2.ZERO)
	if pack.type == "outfit":
		var show := inspecting
		var leads: Array = db.rules.leads.keys()
		for i in leads.size():
			var b = actions["look:" + str(i)]
			if b.over:
				show = i
		var vinyl := center + Vector2(159 - 83 * x, 3)
		disc(vinyl, 227, -time * 1.4, tint)
		draw_arc(vinyl, 222, 0, TAU, 90, tint, 4, true)
		for j in 8:
			draw_arc(vinyl, 199 - j * 8, .32, 1.37, 38, Color("#74708b62"), 2, true)
		var angle := -.108 + .219 * x * direction
		draw_set_transform(center, angle)
		_cover(pack, 456, tint, show)
		draw_set_transform(Vector2.ZERO)
		for i in leads.size():
			var b = actions["look:" + str(i)]
			var c: Vector2 = b.position + b.pivot_offset
			portrait(pack.art[leads[i]], c, 36 if i == show else 31, GOLD if i == show else PAPER)
	else:
		for j in [-1, 1, 0]:
			var at := center + Vector2(j * 156, absi(j) * 34)
			draw_set_transform(at + Vector2(43, 0), j * .29 + .17 * x * direction)
			sleeve_back(pack, Vector2.ZERO, 3.8 if j != 0 else 4.45)
		draw_set_transform(Vector2.ZERO)
	var equipped: bool = wardrobe.worn.get(pack.type) == id
	if equipped:
		var stamp := center + Vector2(-194, -156)
		var size_factor := 1.0 + sin(PI * clampf((.62 - sold) / .32, 0, 1)) * .28
		draw_set_transform(stamp, -.24, Vector2.ONE * size_factor)
		impact(Vector2.ZERO, Vector2(82, 73), BLACK, 10)
		impact(Vector2.ZERO, Vector2(72, 63), MINT, 10)
		pict("check", Vector2.ZERO, 30, BLACK)
	draw_set_transform(TITLE, -.083 - .017 * x)
	brush(Rect2(-286, -116, 572, 161), BLACK, "swipe")
	brush(Rect2(-248, 15, 468, 40), tint, "streak")
	line_text(
		db.say("pack." + id), Rect2(-242, -127, 484, 153), 84, Color.WHITE, FACE, HORIZONTAL_ALIGNMENT_CENTER, 6, BLACK
	)
	brush(Rect2(-182, 44, 364, 66), BLACK, "paint")
	line_text(db.say("pack." + pack.type), Rect2(-164, 44, 328, 66), 29, tint, BODY)
	draw_set_transform(Vector2.ZERO)
	_shelf()


func _cover(pack: Dictionary, side: float, rim: Color, solo := -1) -> void:
	var corner := Vector2.ONE * (-side * .5)
	var poster := Rect2(corner, Vector2.ONE * side)
	draw_rect(Rect2(corner + Vector2(6, 11), poster.size).grow(10), BLACK)
	draw_rect(poster.grow(9), rim)
	draw_rect(poster.grow(3.4), BLACK)
	var leads: Array = db.rules.leads.keys()
	if solo >= 0:
		draw_texture_rect(art(pack.art[leads[solo]]), poster, false)
	else:
		var cols := ceili(sqrt(leads.size()))
		var w := side / cols
		for i in leads.size():
			var at := corner + Vector2(i % cols, floori(float(i) / cols)) * w
			draw_texture_rect(art(pack.art[leads[i]]), Rect2(at, Vector2.ONE * w).grow(-1), false)
	var k := side * .5
	polygon([-k, -k, -k + side * .09, -k, -k, k * .39], Color("#ffffef62"))
	polygon([k, k, k - side * .18, k, k, -k * .5], Color("#ffefdd27"))


func _wallet() -> void:
	draw_set_transform(Vector2(1435, 69), -.06)
	brush(Rect2(-125, -31, 259, 73), BLACK, "tear")
	brush(Rect2(-124, -39, 248, 75), GOLD, "tear")
	for j in range(5):
		draw_line(Vector2(-55, -28 + j * 13), Vector2(-55, -22 + j * 13), Color(BLACK, .52), 2, true)
	pict("mic", Vector2(-82, -2), 17, BLACK)
	line_text(db.say("wallet", {"n": wardrobe.tickets}), Rect2(-46, -32, 152, 62), 29, BLACK)
	draw_set_transform(Vector2.ZERO)


func _shelf() -> void:
	for item in sleeves:
		var current: bool = item.key == items[selected]
		var over: bool = item.button.over or item.button.has_focus()
		var pack: Dictionary = wardrobe.catalog[item.key]
		var at: Vector2 = item.at - Vector2(0, 23 if current else 10 if over else 0)
		draw_set_transform(at, -.06 if current else .041 if over else -.028)
		if current:
			brush(Rect2(-113, 56, 222, 31), GOLD, "streak")
		if pack.type == "outfit":
			_cover(pack, 118, GOLD if current or over else PAPER)
		else:
			for j in [-1, 1, 0]:
				draw_set_transform(at + Vector2(j * 28, 4 * absi(j)), .247 * j)
				sleeve_back(pack, Vector2.ZERO, 1.19)
		draw_set_transform(Vector2.ZERO)

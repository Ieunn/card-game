extends "res://ui/collection/records.gd"

signal requested(key: String)
signal grabbed(id: String)

const Card = preload("res://ui/shared/card.gd")
const COLUMNS := 4
const PAGE_SIZE := COLUMNS * 2
var editor
var page := 0
var kind := "all"
var price := -1
var affinity := ""
var catalog := []
var items := []
var art_cards := []
var prices := []
var clock := 0.0
var draft: Dictionary:
	get: return editor.Band


func show_cards(source) -> void:
	editor = source
	kind = "all"
	price = -1
	page = 0
	refresh()


func refresh() -> void:
	clear_controls()
	items.clear()
	art_cards.clear()
	queue_redraw()
	for i in 3:
		var k: String = ["all", "singer", "record"][i]
		var at := Rect2(111 + i * 104, 34, 102, 57)
		btn("filter:" + k, at, db.say(k), "filter", GOLD if kind == k else DARK, "", 24, -1)
	var genre: String = db.rules.leads[draft.lead].genre
	for i in 2:
		var k: String = "genre" if i == 0 else "neutral"
		var symbol := "genre." + (genre if i == 0 else "neutral")
		var fill: Color = genre_color(db, genre if i == 0 else "") if affinity == k else DARK
		btn(k, Rect2(451 + i * 111, 34, 111, 57), db.say(symbol), "filter", fill, symbol, 24, -2)
	var available: Dictionary = editor.Filter(kind, affinity, price)
	prices = available.prices
	catalog = available.cards
	var gap := minf(60, 344.0 / maxi(1, prices.size() - 1))
	for i in prices.size():
		var j: int = prices[i]
		var center_x: float = 735 + i * gap
		var b = _invisible("cost:" + str(j), Rect2(center_x - 25, 37, 51, 52), str(j))
		b.accessibility_name = db.say("price", {"n": j})
	if page * PAGE_SIZE >= catalog.size():
		page = 0
	if catalog.size() > PAGE_SIZE:
		circle("prev", Vector2(407, 822), "left", "prev", 51)
		circle("next", Vector2(704, 822), "right", "next", 51)
	btn("empty", Rect2(71, 794, 178, 57), db.say("clear"), "tag", DARK, "", 27)
	_cards()
	if draft.has("preset"):
		btn("reset", Rect2(876, 794, 177, 57), db.say("reset"), "tag", DARK, "", 27)


func _cards() -> void:
	for i in range(page * PAGE_SIZE, mini(catalog.size(), (page + 1) * PAGE_SIZE)):
		var c := Card.new()
		add_child(c)
		c.setup(db, catalog[i], "shelf", 220)
		var p := Vector2(180 + (i % COLUMNS) * 253, 291 + floori(float(i % PAGE_SIZE) / COLUMNS) * 324)
		c.place(p)
		c.qty = draft.cards.count(c.key)
		art_cards.append(c)
		items.append(p)
		var b = _invisible("add:" + c.key, Rect2(p - Vector2(112, 147), Vector2(224, 294)), c.title + " " + c.text)
		b.gui_input.connect(_card_input.bind(c.key))


func _activate(key: String) -> void:
	requested.emit(key)


func _card_input(e: InputEvent, id: String) -> void:
	if not e is InputEventMouseButton or not e.pressed:
		return
	if e.button_index == MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		requested.emit("subtract:" + id)
	elif e.button_index == MOUSE_BUTTON_LEFT and editor.CanAdd(id):
		grabbed.emit(id)


func filter(cmd: String, value: String) -> void:
	match cmd:
		"genre", "neutral":
			affinity = "" if affinity == cmd else cmd
			price = -1
			page = 0
		"filter":
			kind = value
			price = -1
			page = 0
		"cost":
			price = -1 if price == int(value) else int(value)
			page = 0
		"next", "prev":
			var count := ceili(float(catalog.size()) / PAGE_SIZE)
			page = posmod(page + (1 if cmd == "next" else -1), count)
	refresh()


func update_counts() -> void:
	for c in art_cards:
		var qty: int = draft.cards.count(c.key)
		if qty != c.qty:
			c.qty = qty
			c.queue_redraw()


func preview_x(incoming: String) -> int:
	return 693 if incoming != "" and catalog.find(incoming) % COLUMNS == COLUMNS - 1 else 962


func _draw() -> void:
	brush(Rect2(105, 87, 983, 10), Color(PAPER, .37), "swipe")
	draw_line(Vector2(430, 46), Vector2(424, 81), Color(PAPER, .5), 2.3, true)
	draw_line(Vector2(687, 46), Vector2(681, 81), Color(PAPER, .5), 2.3, true)
	for k in prices:
		var cmd := "cost:" + str(k)
		var at: Vector2 = actions[cmd].position + actions[cmd].pivot_offset
		if price == k:
			draw_circle(at, 30, MINT, true, -1, true)
		beat_badge(at, k, GOLD if price in [-1, k] or actions[cmd].over else FAINT, 22)
	if catalog.size() > PAGE_SIZE:
		line_text(str(page + 1) + " / " + str(ceili(float(catalog.size()) / PAGE_SIZE)), Rect2(446, 788, 220, 67), 37, PAPER, NUM)
	elif catalog.is_empty():
		disc(Vector2(548, 435), 107, clock * .5, FAINT)


func animate(delta: float, pointer: Vector2, drag: String, incoming: String) -> void:
	var t := 1.0 if app.prefs.reduced else 1 - exp(-delta * db.tempo.card_response)
	if catalog.is_empty() and not app.prefs.reduced:
		clock += delta
		queue_redraw()
	for i in art_cards.size():
		var c = art_cards[i]
		var over: bool = actions["add:" + c.key].over
		var source: bool = drag == c.key
		var selected: bool = incoming == c.key
		var aim: Vector2 = (
			pointer - Vector2(106, 15) if source else items[i] - Vector2(0, 10 if selected else 7 if over else 0)
		)
		c.position = c.position.lerp(aim - c.pivot_offset, t if not source else 1.0)
		c.scale = c.scale.lerp(Vector2.ONE * (.59 if source else 220.0 / Card.W), t)
		c.z_index = 95 if source else 3 if over or selected else 0
		if c.switching != selected:
			c.switching = selected
			c.queue_redraw()
		c.status(c.cost, c.points, true, selected or over)
		c.modulate = Color.WHITE if over or c.qty < db.rules.copies else Color(.73, .70, .80)

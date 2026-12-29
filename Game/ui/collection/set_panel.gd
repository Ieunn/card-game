extends "res://ui/collection/records.gd"

signal requested(key: String)
const Card = preload("res://ui/shared/card.gd")
var editor
var editing := false
var title_changed := false
var name_box: LineEdit
var list := []
var preview
var exchange_flash := ""
var exchange_time := 0.0
var flash := 0.0
var highlight := ""
var swapping := false
var draft: Dictionary:
	get: return editor.Band
var current_name: String:
	get: return name_box.text.strip_edges()


func _activate(key: String) -> void:
	requested.emit(key)


func bind(source, edit: bool, templates: bool) -> void:
	editor = source
	editing = edit
	if editing:
		name_box = LineEdit.new()
		name_box.text = db.title(draft)
		name_box.placeholder_text = db.say("name")
		name_box.max_length = db.rules.name_limit
		name_box.position = Vector2(1150, 37)
		name_box.size = Vector2(282, 57)
		name_box.add_theme_font_override("font", FACE)
		name_box.add_theme_font_size_override("font_size", 31)
		for k in ["normal", "focus", "read_only"]:
			name_box.add_theme_stylebox_override(k, StyleBoxEmpty.new())
		name_box.add_theme_color_override("font_color", PAPER)
		name_box.add_theme_color_override("caret_color", GOLD)
		name_box.add_theme_color_override("selection_color", PINK)
		name_box.text_changed.connect(_rename)
		name_box.text_submitted.connect(func(_value): name_box.release_focus())
		add_child(name_box)
	_invisible("pick_lead", Rect2(1136, 112, 403, 100), db.say("pick"))
	_list()
	if editing:
		btn("save", Rect2(1164, 770, 350, 69), "", "parade", GOLD, "", 35, -1.4)
		_update_save()
	elif templates:
		var known: bool = editor.Known
		var b = btn(
			"adopt",
			Rect2(1164, 770, 350, 69),
			db.say("use" if known else "add_preset"),
			"parade",
			GOLD,
			"collection",
			34,
			-1
		)
		b.locked = not known and app.player.Full
	else:
		btn("edit", Rect2(1137, 776, 127, 63), db.say("edit"), "ticket", PAPER, "", 30, -1)
		btn("use", Rect2(1274, 767, 263, 77), db.say("use"), "parade", GOLD, "play", 34, -1)


func _list() -> void:
	var old := list
	list = []
	for id in draft.cards:
		if not list.has(id):
			list.append(id)
	list.sort_custom(db.by_cost)
	for id in old:
		if id not in list:
			var key: String = "remove:" + id
			var button = actions[key]
			actions.erase(key)
			remove_child(button)
			button.queue_free()
	for i in list.size():
		var id: String = list[i]
		var key := "remove:" + id
		var r := row(i)
		var b = actions.get(key)
		if b == null:
			b = _invisible(key, r, db.name_of(id))
			if not editing:
				b.mouse_default_cursor_shape = Control.CURSOR_ARROW
		else:
			b.position = r.position
			b.size = r.size
			b.pivot_offset = r.size * .5


func refresh() -> void:
	_list()
	_update_save()


func _update_save() -> void:
	var b = actions.save
	var ready: bool = editor.Full
	b.locked = not ready
	b.title = db.say("save" if ready else "cardcount", {"n": db.rules.deck_size - draft.cards.size()})
	b.accessibility_name = b.title
	b.fill = GOLD if ready else FAINT
	b.ink = DARK if b.fill.get_luminance() > .36 else PAPER
	b.icon = "check" if ready else ""
	b.queue_redraw()
	queue_redraw()


func at_point(p: Vector2) -> String:
	for i in list.size():
		if row(i).grow(1).has_point(p):
			return list[i]
	return ""


func hover(dragging: bool, p: Vector2, incoming: String, x: int) -> void:
	var hovered := at_point(p) if dragging else ""
	if highlight != hovered:
		queue_redraw()
	highlight = hovered
	var swap: bool = (incoming != "" or dragging) and editor.Full
	if swapping != swap:
		swapping = swap
		queue_redraw()
	var id := ""
	for item in list:
		if not dragging and actions["remove:" + item].over:
			id = item
			break
	if id == "":
		if preview:
			preview.visible = false
		return
	if not preview or preview.key != id:
		if preview:
			preview.queue_free()
		preview = Card.new()
		add_child(preview)
		preview.setup(db, id, "view", 266)
		preview.z_index = 90
	preview.visible = true
	preview.place(Vector2(x, clampf(row(list.find(id)).get_center().y, 215, 677)))


func _rename(_text: String) -> void:
	title_changed = true
	queue_redraw()


func row(i: int) -> Rect2:
	var h := minf(49.0, 512.0 / maxi(1, list.size()))
	return Rect2(1138, 227 + i * h, 400, h - 2)


func _process(delta: float) -> void:
	if app.overlay:
		if preview:
			preview.visible = false
		return
	if flash > 0 or exchange_time > 0:
		flash = maxf(0, flash - delta)
		exchange_time = maxf(0, exchange_time - delta)
		queue_redraw()


func _draw() -> void:
	var role: Dictionary = db.rules.leads[draft.lead]
	var edge := GOLD if actions.pick_lead.over else PAPER
	setlist(Color(db.rules.genres[role.genre]))
	if not editing:
		line_text(db.title(draft), Rect2(1142, 33, 280, 67), 37, PAPER, FACE, HORIZONTAL_ALIGNMENT_LEFT)
	else:
		draw_line(Vector2(1149, 93), Vector2(1424, 93), Color("#aa7193"), 2)
		pict("edit", Vector2(1403, 70), 14, FAINT)
	line_text(
		str(draft.cards.size()) + " / " + str(db.rules.deck_size),
		Rect2(1438, 35, 95, 63),
		38,
		PINK if flash > 0 else MINT if draft.cards.size() == db.rules.deck_size else FAINT,
		NUM
	)
	brush(Rect2(1126, 106, 424, 110), Color("#482744") if actions.pick_lead.over else BLACK, "tear")
	portrait(db.portrait_of(draft.lead, app.player.Wardrobe.worn), Vector2(1188, 161), 38, edge)
	beat_badge(Vector2(1217, 190), role.cost, GOLD, 16)
	line_text(db.say(draft.lead), Rect2(1246, 112, 167, 43), 29, edge, FACE, HORIZONTAL_ALIGNMENT_LEFT)
	line_text(db.say("genre." + role.genre), Rect2(1394, 118, 90, 32), 23, Color(db.rules.genres[role.genre]))
	insignia(role.genre, Vector2(1387, 134), 13, Color(db.rules.genres[role.genre]))
	pict("swap", Vector2(1504, 135), 13, edge)
	paragraph(db.line(draft.lead), Rect2(1241, 152, 282, 52), 19, FAINT, 2, 0)
	for i in list.size():
		var k: String = list[i]
		var p := row(i)
		var active: bool = k == highlight or actions["remove:" + k].over
		if exchange_time > 0 and k == exchange_flash:
			round_box(p.grow(2.5), Color(MINT, clampf(exchange_time * 5, 0, 1)), 8)
		card_row(db, k, p, active_color(active, i), active, draft.cards.count(k), editing, swapping)


func active_color(over: bool, i: int) -> Color:
	if over:
		return MINT if swapping else GOLD
	return Color("#3a2a48") if i % 2 == 0 else Color("#291e37")

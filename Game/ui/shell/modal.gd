extends "res://ui/shared/panel.gd"

const Pile = preload("res://ui/collection/pile.gd")
var editor
var requested_lead := ""
var history := []
var kind := ""
var panel := Rect2()
var heading := ""
var immediate := false
var portraits := []
var top := 0.0


func build(key: String) -> void:
	kind = key
	heading = db.say(key)
	mouse_filter = MOUSE_FILTER_STOP
	var w := 680
	var h := 370
	match kind:
		"show.decks":
			w = 1308
			h = 814
			heading = db.say("both_decks")
		"deck":
			w = 934
			h = 671
		"settings":
			w = 708
			h = 700
		"pause":
			w = 610
			h = 560
			heading = db.say("pause.title")
		"pick_lead":
			w = mini(1548, 120 + db.rules.leads.size() * 302)
			h = 535
		"profile":
			w = 929
			history = app.player.History()
			h = 241 + maxi(1, history.size()) * 84
		"replace":
			heading = db.say("confirm")
	panel = Rect2(800 - w * .5, 450 - h * .5, w, h)
	top = panel.position.y
	circle("close", Vector2(panel.end.x - 22, top + 21), "close", "close", 56)
	match kind:
		"show.decks":
			var stack := Pile.new()
			add_child(stack)
			var pair: Array = app.gig.session.Bands()
			stack.compare(db, pair, top)
			for i in 2:
				var known: bool = app.player.HasBand(app.gig.session, i)
				var full: bool = not known and app.player.Full
				var label: String = "collection.full" if full else "edit" if known else "copy"
				var b = btn(
					"remix:" + str(i),
					Rect2(262 + 798 * i, top + 713, 278, 64),
					db.say(label),
					"ticket",
					PAPER if full or known else MINT,
					"" if full else "edit" if known else "collection",
					29
				)
				b.locked = full
		"deck":
			var stack := Pile.new()
			add_child(stack)
			stack.setup(db, app.gig.table.deck)
		"settings":
			_build_settings()
		"pause":
			btn("continue", Rect2(617, top + 138, 366, 72), db.say("continue"), "parade", GOLD, "play", 37, -1)
			btn("settings", Rect2(623, top + 237, 356, 61), db.say("settings"), "ticket", PAPER, "settings", 27)
			if app.gig.mode == "online":
				btn("resign", Rect2(650, top + 381, 300, 68), db.say("resign.action"), "tag", DARK, "", 30)
			else:
				if app.gig.can_undo():
					btn("undo", Rect2(623, top + 329, 356, 60), db.say("undo"), "ticket", PAPER, "back", 29)
				elif app.gig.mode != "lesson":
					btn("repeat", Rect2(623, top + 329, 356, 60), db.say("repeat"), "ticket", PAPER, "replay", 29)
				if app.gig.mode == "lesson":
					btn("skip", Rect2(650, top + 413, 300, 64), db.say("skip"), "tag", DARK, "", 30)
				else:
					btn("menu", Rect2(650, top + 426, 300, 64), db.say("menu"), "tag", DARK, "", 31)
		"pick_lead":
			var step := minf(302, 1460.0 / db.rules.leads.size())
			for id in db.rules.leads:
				var rect := Rect2(
					663 + (portraits.size() - (db.rules.leads.size() - 1) * .5) * step, top + 145, 274, 324
				)
				var b = btn("singer:" + id, rect, "", "label", DARK)
				b.accessibility_name = db.say(id) + " " + db.line(id)
				portraits.append(id)
		"profile":
			pass
		_:
			var choice: Dictionary = {
				"swap_lead": ["switch_lead", "switch_lead"],
				"resign": ["quit.online", "resign.action"],
				"replace": ["new", "new"],
				"discard": ["confirm_discard", "abandon"],
				"empty": ["confirm_clear", "clear"],
				"erase.set": ["confirm_erase", "erase"]
			}
			var k: Array = choice[kind]
			btn("cancel", Rect2(545, top + 217, 227, 68), db.say("cancel"))
			btn(k[0], Rect2(802, top + 211, 262, 77), db.say(k[1]), "parade", GOLD, "", 35, -1)
	if not app.prefs.reduced and not immediate:
		pivot_offset = Vector2(800, 450)
		scale = Vector2(.95, .95)
		modulate.a = .45
		var tween := create_tween().set_parallel()
		tween.tween_property(self, "scale", Vector2.ONE, .13).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(self, "modulate:a", 1, .095)


func _build_settings() -> void:
	for i in 2:
		var field: String = ["music", "effects"][i]
		var y := top + 130 + i * 76
		btn("volume:" + field + ":-1", Rect2(756, y, 51, 48), "−", "ticket", PAPER, "", 32)
		btn("volume:" + field + ":1", Rect2(1033, y, 51, 48), "+", "ticket", PAPER, "", 32)
	for i in 4:
		var k: String = ["pace", "motion", "fullscreen", "lang"][i]
		var v: String = [
			str(db.rules.speeds[app.prefs.speed]).trim_suffix(".0") + "×",
			db.say("motion.low" if app.prefs.reduced else "motion.full"),
			db.say("on" if app.prefs.fullscreen else "off"),
			db.say("language." + db.locale)
		][i]
		btn(k, Rect2(808, top + 279 + i * 75, 273, 52), v, "ticket", PAPER, "", 28)
	btn("ok", Rect2(667, top + 592, 266, 67), db.say("ok"), "parade", GOLD, "check", 35, -1)


func _process(_delta: float) -> void:
	if kind == "pick_lead":
		queue_redraw()


func _activate(key: String) -> void:
	super._activate("close" if key in ["ok", "cancel", "continue"] else key)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if not panel.grow(30).has_point(event.position):
			app.navigate.emit("close")


func _draw() -> void:
	draw_rect(FULL.grow(100), Color("#0e061dd5"))
	poster_panel(panel, Color("#22162e"))
	draw_set_transform(Vector2(800, top + 57), -.047)
	var w := clampf(FACE.get_string_size(heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 54).x + 129, 322, panel.size.x - 93)
	brush(Rect2(-w * .5 + 4, -40, w, 95), BLACK, "streak")
	brush(Rect2(-w * .5, -48, w, 95), PINK, "swipe")
	line_text(
		heading, Rect2(-w * .5 + 45, -47, w - 90, 93), 54, Color.WHITE, FACE, HORIZONTAL_ALIGNMENT_CENTER, 5, BLACK
	)
	draw_set_transform(Vector2.ZERO)
	match kind:
		"settings":
			for i in 6:
				var k: String = ["music", "effects", "clock", "motion", "fullscreen", "language"][i]
				line_text(
					db.say(k), Rect2(523, top + 126 + i * 75, 226, 58), 28, PAPER, BODY, HORIZONTAL_ALIGNMENT_LEFT
				)
				if i < 2:
					var value: float = app.prefs.get(k)
					var steps: int = db.rules.volume_steps
					var stride := 180.0 / steps
					for j in steps:
						slash(
							Rect2(829 + j * stride, top + 142 + i * 75, stride * 8 / 9, 30),
							GOLD if j < roundi(value * steps) else Color("#67495f"),
							4
						)
		"profile":
			_draw_history()
		"swap_lead":
			var removed: int = editor.ExcludedBy(requested_lead)
			line_text(db.say("swap_note", {"n": removed}), Rect2(506, top + 111, 588, 78), 27, PAPER, BODY)
		"resign":
			line_text(db.say("resign.note"), Rect2(506, top + 111, 588, 78), 27, PAPER, BODY)
		"replace":
			line_text(db.say("replace"), Rect2(506, top + 111, 588, 78), 29, PAPER, BODY)
		"pick_lead":
			for id in portraits:
				var b = actions["singer:" + id]
				var p: Vector2 = b.position
				var lead: Dictionary = db.rules.leads[id]
				var tone := GOLD if id == editor.Band.lead else MINT if b.over else PAPER
				pasted(Rect2(p, b.size), tone, BLACK, 20)
				brush(Rect2(p + Vector2(16, 9), Vector2(242, 126)), Color(db.rules.genres[lead.genre]), "streak")
				portrait(db.portrait_of(id, app.player.Wardrobe.worn), p + Vector2(137, 87), 68, DARK)
				beat_badge(p + Vector2(201, 146), lead.cost, GOLD, 23)
				line_text(db.say(id), Rect2(p + Vector2(12, 165), Vector2(128, 61)), 36, DARK)
				brush(Rect2(p + Vector2(129, 171), Vector2(141, 51)), BLACK, "paint")
				insignia(lead.genre, p + Vector2(158, 196), 12, Color(db.rules.genres[lead.genre]))
				line_text(
					db.say("genre." + lead.genre),
					Rect2(p + Vector2(173, 176), Vector2(76, 39)),
					24,
					Color(db.rules.genres[lead.genre])
				)
				paragraph(db.line(id), Rect2(p + Vector2(18, 237), Vector2(238, 67)), 21, DARK, 3)


func _draw_history() -> void:
	var list: Array = history
	if list.is_empty():
		disc(Vector2(800, top + 173), 44, .18, PINK)
		line_text(db.say("history.none"), Rect2(557, top + 228, 486, 56), 27, FAINT)
		return
	line_text(db.say("history"), Rect2(393, top + 112, 814, 52), 30, FAINT, FACE, HORIZONTAL_ALIGNMENT_LEFT)
	for i in list.size():
		var row: Dictionary = list[i]
		var won: bool = row.winner == 0
		var color := GOLD if won else FAINT
		var y := top + 208 + i * 84.0
		brush(Rect2(370, y - 40, 860, 79), Color("#362542") if i % 2 == 0 else Color("#140f21"), "tear")
		brush(Rect2(398, y - 29, 87, 59), color, "swipe")
		line_text(db.say("win.short" if won else "lost.short"), Rect2(402, y - 26, 76, 54), 31, DARK)
		line_text(db.say("online" if row.online else "training"), Rect2(484, y - 27, 168, 54), 25, PAPER)
		for seat in 2:
			var lead: String = row.leads[seat]
			var x := 703 if seat == 0 else 994
			portrait(db.rules.leads[lead].portrait, Vector2(x, y), 27, PINK if seat == 0 else MINT)
			line_text(db.say(lead), Rect2(x + 40, y - 27, 102, 54), 27, PAPER, FACE, HORIZONTAL_ALIGNMENT_LEFT)
			line_text(
				str(row.hearts[seat]), Rect2(x + 142, y - 32, 70, 62), 43, GOLD if row.winner == seat else PAPER, NUM
			)
		line_text("/", Rect2(916, y - 31, 40, 60), 41, FAINT, NUM)

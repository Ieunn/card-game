extends "res://ui/records.gd"

var online: bool
var rival := false
var queued := false
var clock := 0.0
var choice := 0
var opponent := -1
var ticked := 0
var note := ""
var level := ""
var selected: int:
	get:
		return opponent if rival else choice


func _init(pvp: bool) -> void:
	online = pvp


func build() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	choice = app.profile.selected
	opponent = app.profile.rivals().keys().find(app.profile.opponent)
	level = app.profile.level
	album_page = floori(float(choice) / PER_PAGE)
	rebuild()


func rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	actions.clear()
	if queued:
		btn("cancel", Rect2(665, 665, 270, 72), db.say("cancel.queue"), "ticket", PAPER, "", 32)
		return
	circle("back", Vector2(63, 62), "back", "back", 58)
	bind_albums(app.profile.bands)
	btn("collection", Rect2(78, 790, 224, 64), db.say("collection"), "ticket", PAPER, "collection", 28, -1)
	if not online:
		_invisible("mine", Rect2(1144, 113, 388, 145), db.say("my_sets"))
		_invisible("their", Rect2(1144, 348, 388, 145), db.say("choose.rival"))
		if rival:
			btn(
				"any",
				Rect2(826, 790, 226, 64),
				db.say("any_band"),
				"ticket",
				MINT if opponent < 0 else PAPER,
				"replay",
				27,
				-1
			)
		var all: Array = db.rules.rivals.keys()
		var w: float = 394.0 / all.size()
		for i in all.size():
			var key: String = all[i]
			btn(
				"bot:" + key,
				Rect2(1145 + i * w, 530, w - 9, 52),
				db.say(key),
				"ticket",
				GOLD if level == key else Color("#55325f"),
				"",
				24
			)
		if not app.profile.ongoing.is_empty():
			btn("resume", Rect2(1163, 639, 351, 64), db.say("resume"), "ticket", MINT, "play", 30, -1)
	var start = btn(
		"start",
		Rect2(1151, 741, 380, 82),
		db.say("queue" if online else "play"),
		"parade",
		GOLD,
		"mic" if online else "play",
		38,
		-1
	)
	start.locked = online and not _available()


func _available() -> bool:
	return app.link != null and app.link.state not in ["version", "config", "identity"]


func _save() -> void:
	app.profile.selected = choice
	if not online:
		app.profile.opponent = app.profile.rivals().keys()[opponent] if opponent >= 0 else ""
		app.profile.level = level
	app.profile.save()


func back() -> void:
	if queued:
		cancel()
		return
	_save()
	app.home()


func cancel() -> void:
	queued = false
	app.link.cancel()
	rebuild()


func _activate(k: String) -> void:
	app.sound.fx("slap", -3)
	var val := k.get_slice(":", 1)
	match k.get_slice(":", 0):
		"back", "cancel":
			back()
		"collection", "resume":
			_save()
			app.action(k)
		"album":
			if rival:
				opponent = int(val)
			else:
				choice = int(val)
			if actions.has("any"):
				rebuild()
		"mine", "their":
			rival = k == "their"
			album_page = maxi(0, floori(float(selected) / PER_PAGE))
			rebuild()
		"any":
			opponent = -1
			rebuild()
		"bot":
			level = val
			rebuild()
		"older", "newer":
			album_page = posmod(album_page + (1 if k == "newer" else -1), ceili(float(sheet_count) / PER_PAGE))
			rebuild()
		"start":
			_save()
			if online:
				begin_search()
			elif app.profile.ongoing.is_empty():
				app.action("play")
			else:
				app.action("replace")


func begin_search() -> void:
	if not _available():
		return
	queued = true
	note = ""
	ticked = Time.get_ticks_msec()
	app.link.queue(db.dress(app.profile.band, app.profile.wardrobe.clothing()))
	rebuild()


func fail(reason: String) -> void:
	queued = false
	note = "" if reason in ["offline", "config", "version", "identity"] else db.say("net." + reason)
	rebuild()


func _process(delta: float) -> void:
	if not app.profile.reduced:
		clock += delta
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(art("stage"), FULL, false)
	draw_rect(FULL, Color("#110923c2"))
	if queued:
		_wait()
		return
	line_text(
		db.say("online" if online else "choose.rival" if rival else "training"),
		Rect2(119, 20, 630, 87),
		52,
		PAPER,
		FACE,
		HORIZONTAL_ALIGNMENT_LEFT
	)
	draw_albums(app.profile.bands, selected, clock)
	round_box(Rect2(1104, 41, 467, 823), BLACK, 27, 3, DARK)
	round_box(Rect2(1104, 34, 467, 823), Color("#281436"), 27, 3, Color("#70476a"))
	if online:
		_show_band()
	else:
		_seat(false)
		_seat(true)
		line_text("VS", Rect2(1248, 264, 180, 71), 54, PINK, NUM)


func _seat(other: bool) -> void:
	var index := opponent if other else choice
	var rect: Rect2 = actions["their" if other else "mine"].get_rect()
	var tint := MINT if other else PINK
	var selected_tint := (
		GOLD if actions["their" if other else "mine"].over else tint if rival == other else Color("#68436a")
	)
	round_box(rect, Color("#120921"), 18, 3, selected_tint)
	var c := rect.position
	line_text(
		db.say("bot" if other else "you"),
		Rect2(c + Vector2(147, 15), Vector2(208, 38)),
		24,
		tint,
		FACE,
		HORIZONTAL_ALIGNMENT_LEFT
	)
	if index >= 0:
		var band: Dictionary = app.profile.bands[index]
		portrait(face_of(band, other), c + Vector2(71, 71), 50, selected_tint)
		line_text(
			db.title(band), Rect2(c + Vector2(147, 51), Vector2(220, 62)), 35, PAPER, FACE, HORIZONTAL_ALIGNMENT_LEFT
		)
	else:
		disc(c + Vector2(71, 71), 48, clock, selected_tint)
		line_text(
			db.say("any_band"),
			Rect2(c + Vector2(147, 51), Vector2(212, 62)),
			32,
			PAPER,
			FACE,
			HORIZONTAL_ALIGNMENT_LEFT
		)
	pict("swap", c + Vector2(351, 31), 14, selected_tint)


func face_of(band: Dictionary, other := false) -> String:
	return db.portrait_of(band.lead, {} if other else app.profile.wardrobe.clothing())


func _show_band() -> void:
	var band: Dictionary = app.profile.bands[choice]
	var lead: Dictionary = db.rules.leads[band.lead]
	var tone := Color(db.rules.genres[lead.genre])
	var center := Vector2(1337, 247)
	disc(center, 151, clock * .7, tone)
	portrait(face_of(band), center, 108, PAPER)
	line_text(db.title(band), Rect2(1141, 418, 393, 64), 47, PAPER)
	var name_width := minf(148, FACE.get_string_size(db.say(band.lead), HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x)
	var genre_width := maxf(
		90, FACE.get_string_size(db.say("genre." + lead.genre), HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x + 35
	)
	var left := center.x - (name_width + genre_width + 21) * .5
	line_text(db.say(band.lead), Rect2(left, 488, name_width + 3, 46), 30, tone)
	var badge := Rect2(left + name_width + 21, 491, genre_width, 40)
	round_box(badge, tone, 8)
	line_text(db.say("genre." + lead.genre), badge, 25, DARK)
	paragraph(db.line(band.lead), Rect2(1151, 549, 370, 75), 24, FAINT, 3)
	var code: String = app.link.state if app.link else "offline"
	if code != "ready" or note != "":
		line_text(
			note if note != "" and code == "ready" else db.say("net." + code), Rect2(1135, 648, 405, 52), 25, GOLD
		)


func _wait() -> void:
	var band: Dictionary = app.profile.bands[choice]
	var c := Vector2(800, 354)
	var elapsed := floori((Time.get_ticks_msec() - ticked) / 1000.0)
	var waiting: bool = app.link.state == "waiting"
	disc(c, 170, clock * 2, MINT)
	draw_arc(c, 182, clock * 2, clock * 2 + 3.8, 70, GOLD, 6, true)
	portrait(face_of(band), c, 122, PAPER)
	line_text(db.say("net." + app.link.state), Rect2(414, 552, 772, 63), 41, PAPER)
	if waiting:
		line_text("%02d:%02d" % [floori(elapsed / 60.0), elapsed % 60], Rect2(657, 608, 286, 44), 31, MINT, NUM)

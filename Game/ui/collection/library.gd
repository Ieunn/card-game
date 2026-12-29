extends "res://ui/collection/records.gd"

const Grid = preload("res://ui/collection/card_grid.gd")
const SetPanel = preload("res://ui/collection/set_panel.gd")
var chosen := 0
var editor
var grid
var sheet
var draft: Dictionary:
	get: return editor.Band
var templates := false
var requested_lead := ""
var shelf: Array:
	get: return app.player.Presets if templates else app.player.Bands
var incoming := ""
var grab := ""
var press_at := Vector2.ZERO
var crossed := false
var pointer := Vector2.ZERO
var clock := 0.0


func build() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	select(app.player.Selected)


func select(i: int) -> void:
	if app.player.Bands.is_empty():
		templates = true
	chosen = clampi(i, 0, shelf.size() - 1)
	editor = app.player.Edit(chosen, templates)
	album_page = floori(float(chosen) / PER_PAGE)
	_layout(false)


func _layout(editing: bool) -> void:
	clear_controls()
	grid = null
	incoming = ""
	grab = ""
	crossed = false
	circle("back", Vector2(63, 62), "back", "back", 58)
	if editing:
		grid = Grid.new()
		add_child(grid)
		grid.setup(app)
		grid.requested.connect(_activate)
		grid.grabbed.connect(_grab)
		grid.show_cards(editor)
	else:
		_albums()
	sheet = SetPanel.new()
	add_child(sheet)
	sheet.setup(app)
	sheet.requested.connect(_activate)
	sheet.bind(editor, editing, templates)
	queue_redraw()


func allow_focus(value: bool) -> void:
	super.allow_focus(value)
	sheet.allow_focus(value)
	if grid:
		grid.allow_focus(value)


func _albums() -> void:
	bind_albums(shelf)
	if not app.player.Bands.is_empty():
		btn(
			"templates",
			Rect2(556, 34, 208, 58),
			db.say("my_sets" if templates else "presets"),
			"ticket",
			PAPER,
			"collection",
			26
		)
	if not app.player.Full:
		btn("create", Rect2(77, 789, 231, 65), db.say("create"), "ticket", PAPER, "new", 30, -1.5)
		btn("copy", Rect2(824, 790, 229, 62), db.say("copy"), "tag", DARK, "collection", 28)
	if not templates:
		btn("erase.set", Rect2(876, 35, 166, 56), db.say("erase"), "tag", DARK, "", 25)


func from_match(source) -> void:
	templates = false
	editor = source
	if editor.Index >= 0:
		chosen = editor.Index
	_start_edit(false, false)


func _start_edit(new: bool, empty: bool) -> void:
	if new:
		editor.Compose(empty)
	_layout(true)


func _update_cards() -> void:
	grid.update_counts()
	sheet.refresh()


func _store() -> void:
	var index: int = editor.Commit(sheet.current_name)
	if index < 0:
		return
	templates = false
	app.sound.fx("claps", -6)
	select(index)


func _change(id: String, add: bool) -> void:
	if not grid:
		return
	var change: String = editor.Modify(id, add, incoming)
	match change:
		"ignore":
			return
		"limit":
			sheet.flash = .32
			app.sound.fx("miss", -8)
			return
		"choose":
			incoming = "" if incoming == id else id
			app.sound.fx("flip", -4)
			return
		"cancel":
			incoming = ""
			return
		"replace":
			sheet.exchange_flash = incoming
			incoming = ""
			app.sound.fx("flip", -7)
		_:
			sheet.exchange_flash = id if add else ""
	sheet.exchange_time = .42
	app.sound.fx("deal", -3, 1.09 if add else .85)
	_update_cards()


func back() -> void:
	if grid:
		if incoming != "":
			incoming = ""
		elif sheet.name_box.has_focus():
			sheet.name_box.release_focus()
		elif sheet.title_changed or editor.Dirty:
			app.navigate.emit("discard")
		else:
			select(chosen)
	else:
		app.navigate.emit("menu")


func command(cmd: String, v: String) -> void:
	if cmd not in ["add", "remove", "subtract", "back"]:
		incoming = ""
	match cmd:
		"album":
			select(int(v))
		"back":
			back()
		"edit", "copy":
			_start_edit(cmd != "edit", false)
		"create":
			_start_edit(true, true)
			app.navigate.emit("pick_lead")
		"templates":
			templates = not templates
			select(0 if templates else app.player.Selected)
		"adopt":
			var known: int = editor.Adopt()
			if known < 0:
				_start_edit(true, false)
				return
			templates = false
			select(known)
		"genre", "neutral", "filter", "cost", "next", "prev":
			grid.filter(cmd, v)
		"save":
			_store()
		"use":
			app.player.Use(chosen)
			app.navigate.emit("menu")
		"reset":
			editor.Reset()
			sheet.name_box.text = db.title(draft)
			grid.refresh()
			sheet.refresh()
		"confirm_clear":
			editor.Clear()
			_update_cards()
		"confirm_erase":
			if templates:
				return
			app.player.Remove(chosen)
			select(app.player.Selected)
		"confirm_discard":
			select(chosen)
		"singer", "switch_lead":
			if cmd == "singer":
				if draft.lead == v:
					return
				requested_lead = v
				if editor.ExcludedBy(v) > 0:
					app.navigate.emit("swap_lead")
					return
			if not grid:
				if templates and app.player.Full:
					return
				_start_edit(templates, false)
			editor.ChangeLead(requested_lead)
			incoming = ""
			grid.show_cards(editor)
			sheet.refresh()
		"subtract":
			if incoming == "":
				_change(v, false)
			else:
				incoming = ""
		"add", "remove":
			_change(v, cmd == "add")
		"older", "newer":
			album_page = posmod(album_page + (1 if cmd == "newer" else -1), ceili(float(shelf.size()) / PER_PAGE))
			select(album_page * PER_PAGE)
		_:
			app.navigate.emit(cmd)


func _activate(k: String) -> void:
	if k.get_slice(":", 0) not in ["add", "remove", "subtract"]:
		app.sound.fx("slap", -2)
	command(k.get_slice(":", 0), k.get_slice(":", 1))


func _grab(id: String) -> void:
	grab = id
	press_at = pointer


func _drop() -> void:
	var from := grab
	grab = ""
	if not crossed:
		return
	crossed = false
	var b = grid.actions["add:" + from]
	b.down = false
	b.set_process(true)
	get_viewport().set_input_as_handled()
	incoming = ""
	if not Rect2(1111, 136, 455, 622).has_point(pointer):
		return
	if not editor.Full:
		_change(from, true)
	else:
		var old: String = sheet.at_point(pointer)
		if old != "":
			incoming = from
			_change(old, false)


func _input(e: InputEvent) -> void:
	if app.overlay or not e is InputEventMouse:
		return
	pointer = e.position
	if grab != "":
		if e is InputEventMouseMotion and pointer.distance_to(press_at) > db.tempo.album_drag_threshold:
			crossed = true
		if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_drop()
		return
	if e is InputEventMouseButton and e.pressed and e.position.x < 1115:
		if e.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
			var next: bool = e.button_index == MOUSE_BUTTON_WHEEL_DOWN
			var k := ("next" if next else "prev") if grid else ("newer" if next else "older")
			if (grid.actions if grid else actions).has(k):
				get_viewport().set_input_as_handled()
				command(k, "")


func _process(delta: float) -> void:
	if app.overlay:
		return
	var x := 962
	if grid:
		grid.animate(delta, pointer, grab if crossed else "", incoming)
		x = grid.preview_x(incoming)
	elif not app.prefs.reduced:
		clock += delta
		queue_redraw()
	sheet.hover(crossed, pointer, incoming, x)


func _draw() -> void:
	wall()
	if not grid:
		page_title(db.say("presets" if templates else "my_sets"))
		draw_albums(shelf, chosen, clock)

extends "res://test/input.gd"

var failures := []
var count := 0


func check(ok: bool, step: String) -> void:
	count += 1
	if not ok:
		failures.append(step)
		printerr("FAILED ", step)


func tap(key: String) -> void:
	var board = app.overlay if app.overlay else app.screen
	check(board.actions.has(key), "control " + key)
	if not board.actions.has(key):
		return
	var b = board.actions[key]
	check(not b.locked and b.visible, "enabled " + key)
	await click(b.get_global_transform() * b.pivot_offset, 3)
	await frames(8)


func grab(id: String) -> void:
	await move_to(Vector2(51, 684))
	await frames(12)
	await snap(id)


func compose() -> void:
	await tap("collection")
	await tap("create")
	await tap("singer:dj")
	var editor = app.screen
	check(editor.actions.save.locked, "empty draft")
	editor.name_box.text = "霓虹假日"
	editor.name_box.text_changed.emit(editor.name_box.text)
	await tap("genre")
	var pool: Array = editor.catalog.duplicate()
	for id in pool:
		for j in app.db.rules.copies:
			await tap("add:" + id)
	check(editor.draft.cards.size() == 12, "all six electronic cards")
	await tap("genre")
	var used := []
	for id in editor.catalog.slice(0, 8):
		if app.db.cards[id].has("genre"):
			continue
		for j in 2:
			await tap("add:" + id)
		used.append(id)
		if used.size() == 3:
			break
	check(not editor.actions.save.locked and editor.draft.cards.size() == 18, "complete custom list")
	await grab("custom")
	var plus: String = editor.catalog[6]
	await tap("add:" + plus)
	check(editor.incoming == plus, "select exchange")
	await tap("remove:" + used[0])
	check(editor.draft.cards.size() == 18 and editor.draft.cards.has(plus), "swap one copy")
	await tap("save")
	check(app.profile.band.lead == "dj" and app.profile.band.name == "霓虹假日", "name and singer saved")
	check(app.profile.bands.size() == 9 and app.profile.selected == 8 and editor.album_page == 1, "new shelf")
	await grab("saved")
	await tap("older")
	await tap("newer")
	await tap("use")
	check(app.screen is Boot.Home and app.profile.selected == 8, "choose custom")


func rehearsal() -> void:
	await tap("training")
	await tap("their")
	await tap("newer")
	await tap("album:8")
	await tap("mine")
	await tap("older")
	await tap("album:3")
	await tap("bot:ace")
	await grab("coach")
	await tap("start")
	await frames(18)
	var h: Dictionary = app.gig.show.header
	check(h.bands[0].preset == "late" and h.bands[1].name == "霓虹假日" and h.level == "ace", "real personal rival")
	await tap("pause_menu")
	await tap("menu")
	await tap("collection")
	await tap("newer")
	await tap("album:8")
	await tap("erase.set")
	await tap("confirm_erase")
	check(app.profile.opponent == "" and app.profile.bands.size() == 8, "deleted rival cleared")


func restore() -> void:
	for i in 8:
		await tap("erase.set")
		await tap("confirm_erase")
	check(app.profile.bands.is_empty() and app.screen.templates, "last preset removed")
	await tap("back")
	await tap("online")
	check(app.screen is Boot.Library, "no queue without deck")
	await tap("album:2")
	await tap("adopt")
	check(app.profile.band.preset == "curtain" and app.profile.selected == 0, "restore one")
	await tap("edit")
	await tap("empty")
	await tap("confirm_clear")
	check(app.screen.draft.cards.is_empty(), "empty")
	await tap("reset")
	check(app.screen.draft.cards == app.db.sets.curtain.cards, "reset")
	await tap("save")
	await tap("use")
	await tap("training")
	await tap("resume")
	check(app.gig.show.header.bands[1].name == "霓虹假日", "saved match independent of the shelf")
	await tap("pause_menu")
	await tap("menu")


func run() -> void:
	app.profile.soundcheck = true
	await frames(17)
	await compose()
	if failures.is_empty():
		await rehearsal()
	if failures.is_empty():
		await restore()
	if failures.is_empty():
		print("PASS collection ", count, " checks")
	app.request_exit(0 if failures.is_empty() else 1)

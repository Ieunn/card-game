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
	var b = button(board, key)
	check(b != null, "control " + key)
	if b == null:
		return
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
	check(editor.sheet.actions.save.locked, "empty draft")
	editor.sheet.name_box.text = "霓虹假日"
	editor.sheet.name_box.text_changed.emit(editor.sheet.name_box.text)
	var original_field = editor.sheet.name_box
	await tap("genre")
	check(editor.sheet.name_box == original_field and original_field.text == "霓虹假日", "filter retains input")
	var pool: Array = editor.grid.catalog.duplicate()
	var title_field = editor.sheet.name_box
	var first_card = editor.grid.art_cards.front()
	for id in pool:
		for j in app.db.rules.copies:
			await tap("add:" + id)
	check(editor.sheet.name_box == title_field and editor.grid.art_cards.front() == first_card, "editing retains nodes")
	check(editor.draft.cards.size() == 12, "all six electronic cards")
	await tap("genre")
	var used := []
	for id in editor.grid.catalog.slice(0, 8):
		if app.db.cards[id].has("genre"):
			continue
		for j in 2:
			await tap("add:" + id)
		used.append(id)
		if used.size() == 3:
			break
	check(not editor.sheet.actions.save.locked and editor.draft.cards.size() == 18, "complete custom list")
	await grab("custom")
	var plus: String = editor.grid.catalog[6]
	await tap("add:" + plus)
	check(editor.incoming == plus, "select exchange")
	await tap("remove:" + used[0])
	check(editor.draft.cards.size() == 18 and editor.draft.cards.has(plus), "swap one copy")
	var card = editor.grid.actions["add:" + plus]
	await move_to(card.get_global_transform() * card.pivot_offset)
	press(true)
	await move_to(editor.sheet.row(editor.sheet.list.find(used[0])).get_center(), 12)
	press(false)
	await frames(6)
	check(editor.draft.cards.count(plus) == 2 and not editor.draft.cards.has(used[0]), "drag to exchange")
	await move_to(card.get_global_transform() * card.pivot_offset)
	press(true, MOUSE_BUTTON_RIGHT)
	press(false, MOUSE_BUTTON_RIGHT)
	await frames(5)
	check(editor.draft.cards.count(plus) == 1 and editor.sheet.actions.save.locked, "right click removes one")
	await tap("add:" + used[0])
	await tap("save")
	check(selected().lead == "dj" and selected().name == "霓虹假日", "name and singer saved")
	check(app.ui.player.Bands.size() == 9 and app.ui.player.Selected == 8 and editor.album_page == 1, "new shelf")
	await grab("saved")
	await tap("older")
	await tap("newer")
	await tap("use")
	check(app.screen is Boot.Home and app.ui.player.Selected == 8, "choose custom")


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
	var bands: Array = app.gig.session.Bands()
	check(bands[0].preset == "late" and bands[1].name == "霓虹假日" and app.ui.player.Level == "ace", "real personal rival")
	await tap("pause_menu")
	await tap("menu")
	await tap("collection")
	await tap("newer")
	await tap("album:8")
	await tap("erase.set")
	await tap("confirm_erase")
	check(app.ui.player.Opponent == -1 and app.ui.player.Bands.size() == 8, "deleted rival cleared")


func restore() -> void:
	for i in 8:
		await tap("erase.set")
		await tap("confirm_erase")
	check(app.ui.player.Bands.is_empty() and app.screen.templates, "last preset removed")
	await tap("back")
	await tap("online")
	check(app.screen is Boot.Library, "no queue without deck")
	await tap("album:2")
	await tap("adopt")
	check(selected().preset == "curtain" and app.ui.player.Selected == 0, "restore one")
	await tap("edit")
	await tap("empty")
	await tap("confirm_clear")
	check(app.screen.draft.cards.is_empty(), "empty")
	await tap("reset")
	check(app.screen.draft.cards == app.ui.player.Presets[2].cards, "reset")
	await tap("save")
	await tap("use")
	await tap("training")
	await tap("resume")
	check(app.gig.session.Bands()[1].name == "霓虹假日", "saved match independent of the shelf")
	await tap("pause_menu")
	await tap("menu")


func run() -> void:
	app.ui.player.Graduate()
	await frames(17)
	await compose()
	if failures.is_empty():
		await rehearsal()
	if failures.is_empty():
		await restore()
	if failures.is_empty():
		print("PASS collection ", count, " checks")
	app.request_exit(0 if failures.is_empty() else 1)

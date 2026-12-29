extends "res://test/input.gd"

var checks := 0
var failed := false
var label := ""
var fast := true


func check(ok: bool, where: String) -> bool:
	checks += 1
	if not ok and not failed:
		printerr("FAILED ", where, " during ", label)
		failed = true
		quit(1)
	return ok


func tap(key: String) -> void:
	if failed:
		return
	label = key
	var panel = app.overlay if app.overlay else app.screen
	var b = button(panel, key)
	if not check(b != null, "button " + key):
		return
	if not check(b.visible and not b.locked, "enabled " + key):
		return
	await click(b.get_global_transform() * b.pivot_offset, 3)
	await frames(8)


func stable(id: String, delay := 16) -> void:
	if failed:
		return
	await move_to(Vector2(36, 305))
	await frames(delay)
	await snap(id)


func ready_to_act() -> void:
	for j in 2600:
		if app.overlay or app.gig.state == "idle":
			break
		await process_frame
	await frames(10)
	check(app.overlay != null or app.gig.state == "idle", "wait for turn")


func tutorial() -> void:
	await tap("training")
	check(app.gig and app.gig.mode == "lesson", "first rehearsal")
	await stable("intro")
	var first: int = app.screen.cards.hand[0].uid
	var hint: Array = app.gig.table.hints[first].targets
	for method in ["right", "escape", "outside"]:
		await move_to(app.screen.cards.hand[0].center())
		press(true)
		await frames(2)
		match method:
			"right":
				press(true, MOUSE_BUTTON_RIGHT)
				press(false, MOUSE_BUTTON_RIGHT)
			"escape":
				await key(KEY_ESCAPE)
			"outside":
				await move_to(Vector2(50, 170))
		press(false)
		await frames(4)
		check(app.overlay == null and app.gig.table.played == 0, "cancel " + method)
		check(hint == [0] and app.gig.table.hints[first].targets == [0], "still playable " + method)
	await click(app.screen.cards.hand[0].center())
	await ready_to_act()
	check(app.screen.state.beats == 0 and app.screen.state.played == 1, "one beat")
	await tap("pass")
	await ready_to_act()
	if not check(app.screen.cards.stage.size() == 2 and app.screen.cards.hand.size() >= 1, "second turn"):
		return
	await stable("intro2")
	check(app.screen.cards.hand[0].key == "duck", "lesson hand")
	await move_to(app.screen.cards.hand[0].center())
	press(true)
	await frames(2)
	await move_to(Vector2(800, 303), 12)
	await frames(14)
	check(app.screen.pointer.gap == 1, "drag preview")
	await snap("gap")
	press(false)
	await frames(9)
	await ready_to_act()
	await stable("graduate", 30)
	if not check(app.overlay and app.overlay.kind == "graduation", "trio ends show"):
		return
	check(app.screen.state.stage[1].id == "duck" and app.gig.table.winner == 0, "between two neighbors")
	await tap("graduate")
	check(app.ui.player.Graduated and app.screen is Boot.Lineup, "tutorial consumed")
	await stable("practice")
	await tap("their")
	await tap("album:3")
	await tap("bot:chill")
	await stable("rival")
	await tap("mine")
	await tap("album:5")
	await tap("start")
	await ready_to_act()
	check(app.gig.mode == "play" and app.gig.session.Bands()[1].preset == "late", "practice selected decks")
	await stable("mulligan")
	await click(app.screen.cards.hand[0].center())
	await tap("keep")
	await ready_to_act()
	await stable("table")
	await tap("pause_menu")
	await stable("pause")
	await tap("menu")
	check(app.ui.player.Ongoing, "resume saved")
	await tap("training")
	check(app.screen is Boot.Lineup, "no forced lesson")
	await tap("resume")
	await ready_to_act()
	check(not app.gig.table.opening, "resume on board")


func play_game() -> void:
	var upgraded := false
	var stacked := false
	for step in 125:
		if app.overlay or failed:
			break
		var t: Dictionary = app.gig.table
		if not check(app.gig.human(), "turn"):
			return
		if not t.offers.is_empty():
			if t.offers[0].talent:
				upgraded = true
				await stable("talent")
				await click(app.screen.cards.offers[1].center())
			else:
				await click(app.screen.cards.offers[0].center())
		else:
			var m: Array = Observer.choose(t)
			if m[0] == "pass":
				await tap("pass")
			else:
				await perform_play(m)
		await ready_to_act()
		if upgraded and not stacked and app.screen.cards.stage.size() >= 3:
			await stable("climax")
			stacked = true
	if not check(app.overlay and app.overlay.kind == "result", "practice finish"):
		return
	check(upgraded, "solo selected")
	check(app.ui.player.History().size() == 1 and not app.ui.player.Ongoing, "one result")
	await stable("result", 36)
	await tap("show.decks")
	await stable("both")
	await tap("close")
	await tap("menu")
	await tap("profile")
	await stable("profile")
	check(not app.ui.player.History()[0].has("moves") and app.overlay.actions.size() == 1, "summary only")
	await tap("close")


func albums() -> void:
	await tap("collection")
	await stable("albums")
	await tap("pick_lead")
	await stable("roles")
	await tap("close")
	await tap("edit")
	await stable("builder")
	await tap("neutral")
	for id in app.screen.grid.catalog:
		check(not app.db.cards[id].has("genre"), "neutral filter")
	await tap("genre")
	await stable("class")
	for c in app.screen.grid.art_cards:
		check(app.db.cards[c.key].genre == "electro", "genre filter")
	await tap("pick_lead")
	await tap("singer:snow")
	await tap("switch_lead")
	check(app.screen.draft.cards.size() < 18 and selected().lead == "dj", "genre switch is a draft")
	await tap("back")
	await tap("confirm_discard")
	await tap("erase.set")
	await tap("confirm_erase")
	check(app.ui.player.Bands.size() == 7, "delete preset")
	await tap("templates")
	await tap("album:5")
	await tap("adopt")
	check(app.ui.player.Bands.size() == 8 and selected().preset == "session", "restore preset")
	await tap("create")
	await tap("singer:summer")
	check(app.screen.draft.cards.is_empty() and app.screen.draft.lead == "summer", "compose from scratch")
	await tap("back")
	if app.overlay:
		await tap("confirm_discard")
	await tap("back")


func targeting() -> void:
	app._stage(Fixtures.WithHand(["headset", "duck"], []))
	await frames(15)
	var id: int = app.screen.cards.hand[0].uid
	var targets: Array = app.gig.table.hints[id].targets.duplicate()
	await click(app.screen.cards.hand[1].center())
	check(app.screen.pointer.held == -1 and app.gig.table.played == 0, "unaffordable")
	await click(app.screen.cards.hand[0].center())
	check(app.screen.pointer.selected == id, "targeting")
	await click(Vector2(763, 121))
	check(app.screen.pointer.selected == -1 and app.gig.table.hints[id].targets == targets, "cancel target")
	await key(KEY_1)
	await key(KEY_ESCAPE)
	check(app.overlay == null and app.gig.table.hints[id].targets == targets, "keyboard cancel")
	await key(KEY_1)
	await key(KEY_Q)
	await ready_to_act()
	check(app.gig.table.played == 1 and app.gig.table.beats == 1, "keyboard play after cancellation")
	await key(KEY_Z)
	check(app.gig.table.played == 0 and app.gig.table.hints[id].targets == targets, "keyboard undo")
	app.home()


func record_exit(reduced: bool) -> void:
	if app.ui.prefs.reduced != reduced:
		app._setting("motion")
	app._stage(Fixtures.WithHand(["soda", "loop", "peach"], []))
	await frames(18)
	await click(app.screen.cards.hand[0].center())
	if not reduced and app.screen.cards.temp_card:
		await snap("soda")
	await ready_to_act()
	check(app.gig.table.beats == 3 and app.gig.table.hand.size() == 2, "soda resolved")
	await move_to(app.screen.Formation.RECORD)
	await frames(18)
	if not reduced:
		await snap("soda_gone")
	check(app.screen.cards.temp_card == null and app.screen.pointer.hot == -1, "no persistent target")
	for c in app.screen.cards.get_children():
		if c is Boot.Desk.CardLayer.Card:
			check(c.zone != "show", "sleeve retired")
	await click(app.screen.cards.hand[0].center())
	await ready_to_act()
	check(app.gig.table.beats == 2 and app.gig.table.hand.size() == 1, "soda still repeatable")
	app.home()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "en" in args:
		app._setting("lang")
		app.home()
		out = out.path_join("en")
		DirAccess.make_dir_recursive_absolute(out)
	await stable("home", 39)
	await tap("store")
	await stable("shop")
	await tap("select:festival")
	await tap("look:3")
	await stable("look")
	await tap("pack:festival")
	await tap("select:mint")
	await tap("pack:mint")
	await stable("back_cover")
	check(app.ui.player.Wardrobe.tickets == 4, "redeem")
	await tap("back")
	await tap("settings")
	await stable("settings")
	await tap("close")
	await tutorial()
	if failed:
		return
	await play_game()
	if failed:
		return
	await albums()
	if failed:
		return
	await tap("online")
	await stable("online")
	await tap("back")
	app._stage(app.services.Lesson())
	await frames(12)
	await tap("skip")
	check(app.ui.player.Graduated and app.screen is Boot.Lineup, "skip")
	await targeting()
	await record_exit(false)
	await record_exit(true)
	print("PASS input checks ", checks)
	app.request_exit(1 if failed else 0)

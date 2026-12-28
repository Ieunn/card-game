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
	if not check(panel.actions.has(key), "button " + key):
		return
	var b = panel.actions[key]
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
	await click(app.screen.hand[0].center())
	await ready_to_act()
	check(app.screen.state.beats == 0, "one beat")
	await tap("pass")
	await ready_to_act()
	if not check(app.screen.stage.size() == 2 and app.screen.hand.size() >= 1, "second turn"):
		return
	await stable("intro2")
	check(app.screen.hand[0].key == "duck", "lesson hand")
	await move_to(app.screen.hand[0].center())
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
	check(app.screen.state.stage[1].id == "duck" and app.gig.show.table.winner == 0, "between two neighbors")
	await tap("graduate")
	check(app.profile.soundcheck and app.screen is Boot.Lineup, "tutorial consumed")
	await stable("practice")
	await tap("their")
	await tap("album:3")
	await tap("bot:chill")
	await stable("rival")
	await tap("mine")
	await tap("album:5")
	await tap("start")
	await ready_to_act()
	check(app.gig.mode == "play" and app.gig.show.header.bands[1].preset == "late", "practice selected decks")
	await stable("mulligan")
	await click(app.screen.hand[0].center())
	await tap("keep")
	await ready_to_act()
	await stable("table")
	await tap("pause_menu")
	await stable("pause")
	await tap("menu")
	check(not app.profile.ongoing.is_empty(), "resume saved")
	await tap("training")
	check(app.screen is Boot.Lineup, "no forced lesson")
	await tap("resume")
	await ready_to_act()
	check(not app.gig.show.table.opening, "resume on board")


func play_game() -> void:
	var upgraded := false
	var stacked := false
	for step in 125:
		if app.overlay or failed:
			break
		var t: Dictionary = app.gig.show.table
		if not check(app.gig.human(), "turn"):
			return
		if not t.offers.is_empty():
			if t.offers[0].get("kind") == "talent":
				upgraded = true
				await stable("talent")
				await click(app.screen.offers[1].center())
			else:
				await click(app.screen.offers[0].center())
		else:
			var m: Array = app.gig.show.plan()
			if m[0] == "pass":
				await tap("pass")
			else:
				await perform_play(m)
		await ready_to_act()
		if upgraded and not stacked and app.screen.stage.size() >= 3:
			await stable("climax")
			stacked = true
	if not check(app.overlay and app.overlay.kind == "result", "practice finish"):
		return
	check(upgraded, "solo selected")
	check(app.profile.shows.size() == 1 and app.profile.ongoing.is_empty(), "one result")
	await stable("result", 36)
	await tap("show.decks")
	await stable("both")
	await tap("close")
	await tap("menu")
	check(not app.screen.actions.has("watch"), "no replays on home")
	await tap("profile")
	await stable("profile")
	check(not app.profile.shows[0].has("moves") and app.overlay.actions.size() == 1, "summary only")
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
	for id in app.screen.catalog:
		check(not app.db.cards[id].has("genre"), "neutral filter")
	await tap("genre")
	await stable("class")
	for c in app.screen.art_cards:
		check(app.db.cards[c.key].genre == "electro", "genre filter")
	await tap("pick_lead")
	await tap("singer:snow")
	await tap("switch_lead")
	check(app.screen.draft.cards.size() < 18 and app.profile.band.lead == "dj", "genre switch is a draft")
	await tap("back")
	await tap("confirm_discard")
	await tap("erase.set")
	await tap("confirm_erase")
	check(app.profile.bands.size() == 7, "delete preset")
	await tap("templates")
	await tap("album:5")
	await tap("adopt")
	check(app.profile.bands.size() == 8 and app.profile.band.preset == "session", "restore preset")
	await tap("create")
	await tap("singer:summer")
	check(app.screen.draft.cards.is_empty() and app.screen.draft.lead == "summer", "compose from scratch")
	await tap("back")
	if app.overlay:
		await tap("confirm_discard")
	await tap("back")


func record_exit(reduced: bool) -> void:
	app.profile.reduced = reduced
	app.enter("play", {}, false, true)
	var t: Dictionary = app.gig.show.table
	var dealer = app.gig.Show.Dealer
	t.side = 0
	t.opening = false
	t.beats = 2
	t.hands[0] = [dealer.make(t, "soda"), dealer.make(t, "loop"), dealer.make(t, "peach")]
	app.gig.bind(app.screen)
	await frames(18)
	await click(app.screen.hand[0].center())
	if not reduced and app.screen.temp_card:
		await snap("soda")
	await ready_to_act()
	check(t.beats == 3 and t.last == "soda", "soda resolved")
	await move_to(app.screen.Formation.RECORD)
	await frames(18)
	if not reduced:
		await snap("soda_gone")
	check(app.screen.temp_card == null and app.screen.pointer.hot == -1, "no persistent target")
	for c in app.screen.get_children():
		if c is Boot.Desk.Card:
			check(c.zone != "show", "sleeve retired")
	await click(app.screen.hand[0].center())
	await ready_to_act()
	check(t.beats == 2 and t.hands[0].size() == 1, "soda still repeatable")
	app.home()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "en" in args:
		app.db.locale = "en"
		app.profile.language = "en"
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
	check(app.profile.wardrobe.tickets == 4, "redeem")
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
	app.profile.soundcheck = false
	await tap("training")
	await tap("skip")
	check(app.profile.soundcheck and app.screen is Boot.Lineup, "skip")
	await record_exit(false)
	await record_exit(true)
	print("PASS input checks ", checks)
	app.request_exit(1 if failed else 0)

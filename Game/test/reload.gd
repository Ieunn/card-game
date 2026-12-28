extends "res://test/roundtrip.gd"

const Store = preload("res://content/json_store.gd")
var base := ""
var drop := ""
var marker := ""


func configure() -> void:
	no_snapshots = true
	base = ProjectSettings.globalize_path("user://release_%s" % Time.get_ticks_usec())
	drop = base.path_join("releases/gig-2")
	marker = base.path_join("active.json")
	DirAccess.make_dir_recursive_absolute(drop)
	app.data_root = base


func publish(key: String) -> void:
	check(Store.write(marker, {"revision": key}) == OK, "publish marker")


func run() -> void:
	var original: String = app.db.signature
	var goal: int = app.db.rules.goal
	app.profile.soundcheck = true
	app.profile.music = .43
	app.profile.selected = 2
	var first: Dictionary = app.profile.band.duplicate(true)
	var remix := first.duplicate(true)
	remix.erase("preset")
	remix.name = "返场"
	app.profile.bands.append(remix)
	app.profile.wardrobe.select("night")
	await frames(50)
	await tap("training")
	if not check(app.screen is Boot.Lineup, "select practice"):
		return
	await tap("start")
	await ready_to_act()
	await tap("keep")
	await ready_to_act()
	for name in Boot.Releases.TABLES:
		var path: String = drop.path_join(name + ".json")
		var src: String = "res://data/" + name + ".json"
		var data = Store.read(src)
		if name == "show":
			data.goal = goal + 3
			data.set_limit = app.db.sets.size()
		elif name == "shop":
			data.packs.erase("night")
		elif name == "zh_CN":
			data.title = "巡演"
		var output := FileAccess.open(path, FileAccess.WRITE)
		output.store_string(JSON.stringify(data, "", false))
		output.close()
	publish("gig-2")
	await frames(45)
	check(app.db.signature == original and app.gig != null, "practice pins the old book")
	await tap("pause_menu")
	await tap("menu")
	await frames(45)
	check(app.db.signature != original and app.db.rules.goal == goal + 3, "activate at home")
	check(app.db.words.zh_CN.title == "巡演", "localized text reloaded")
	check(app.profile.soundcheck and app.profile.music == .43 and app.profile.band == first, "player preferences")
	check(not app.profile.bands.has(remix) and app.profile.wardrobe.clothing().outfit == "", "temporarily unavailable")
	var saved: Dictionary = app.profile.snapshot()
	check(saved.bands.has(remix) and saved.collection.owned.has("night"), "inactive items survive a save")
	check(app.profile.ongoing.is_empty() and not app.profile.editions[original].ongoing.is_empty(), "edition shelf")
	var next: String = app.db.signature
	var cache := base.path_join("session.json")
	var settings := Boot.Gateway.settings_at(base)
	var gateway = Boot.Gateway.new(app.db, settings, cache, Callable(), Callable(), base)
	gateway._save("test-key")
	check(not gateway.idle() and gateway.folder == base, "returning seat and trust path")
	var old := Boot.Gateway.saved_session(cache, settings)
	check(old.release == "gig-2", "session remembers the release")
	gateway._save("")
	gateway.shutdown()
	publish("../escape")
	await frames(40)
	check(app.db.signature == next, "invalid name ignored")
	publish("incomplete")
	await frames(40)
	check(app.db.signature == next, "partial update ignored")
	publish("base")
	var versions := Boot.Releases.new(base)
	check(versions.initial(old.release).signature == next, "restart uses the pending seat's edition")
	check(versions.poll("gig-2", 1.1).signature == original, "returning player catches up when idle")
	await frames(40)
	check(app.db.signature == original and not app.profile.ongoing.is_empty(), "rollback restores practice")
	check(app.profile.bands.has(remix) and app.profile.wardrobe.clothing().outfit == "night", "restore collection")
	for name in Boot.Releases.TABLES:
		DirAccess.remove_absolute(drop.path_join(name + ".json"))
	for path in [marker, drop, drop.get_base_dir(), base]:
		DirAccess.remove_absolute(path)
	if not failed:
		print("PASS release ", checks, " checks")
	app.request_exit(1 if failed else 0)

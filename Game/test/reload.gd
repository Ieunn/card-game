extends "res://test/roundtrip.gd"

var base := ""
var drop := ""
var marker := ""


func configure() -> void:
	no_snapshots = true
	base = ProjectSettings.globalize_path("user://release_%s" % Time.get_ticks_usec())
	drop = base.path_join("releases/gig-2")
	marker = base.path_join("active.json")
	copy_content(base)
	copy_content(drop)
	app.data_root = base


func copy_content(folder: String) -> void:
	for group in ["client", "shared"]:
		var source: String = Boot.Concert.ContentPath().path_join(group)
		var target := folder.path_join(group)
		DirAccess.make_dir_recursive_absolute(target)
		for file in DirAccess.get_files_at(source):
			check(DirAccess.copy_absolute(source.path_join(file), target.path_join(file)) == OK, file)


func write_file(path: String, text: String) -> void:
	var output := FileAccess.open(path, FileAccess.WRITE)
	output.store_string(text)
	output.close()


func publish(key: String) -> void:
	write_file(marker, JSON.stringify({"revision": key}))


func run() -> void:
	var original: String = app.db.signature
	var goal: int = app.db.rules.goal
	app.ui.player.Graduate()
	app._setting("music", -2)
	var volume: float = app.ui.prefs.music
	check(is_equal_approx(volume, .5), "two volume steps")
	app.ui.player.Use(2)
	var first: Dictionary = selected().duplicate(true)
	await frames(50)
	await tap("training")
	if not check(app.screen is Boot.Lineup, "select practice"):
		return
	await tap("start")
	await ready_to_act()
	await tap("keep")
	await ready_to_act()
	var rules := drop.path_join("shared/show.json")
	var words := drop.path_join("client/zh_CN.json")
	write_file(rules, FileAccess.get_file_as_string(rules).replace('"goal": %d' % goal, '"goal": %d' % (goal + 3)))
	write_file(words, FileAccess.get_file_as_string(words).replace(app.db.say("title"), "巡演"))
	publish("gig-2")
	await frames(75)
	check(app.db.signature == original and app.gig != null, "practice pins the old book")
	await tap("pause_menu")
	await tap("menu")
	await frames(75)
	check(app.db.signature != original and app.db.rules.goal == goal + 3, "activate at home")
	check(app.db.words.zh_CN.title == "巡演", "localized text reloaded")
	check(app.ui.player.Graduated and app.ui.prefs.music == volume and selected() == first, "player preferences")
	check(not app.ui.player.Ongoing, "start fresh when the rules change")
	var next: String = app.db.signature
	publish("../escape")
	await frames(75)
	check(app.db.signature == next, "invalid name ignored")
	publish("incomplete")
	await frames(75)
	check(app.db.signature == next, "partial update ignored")
	publish("base")
	await frames(75)
	check(app.db.signature == original and not app.ui.player.Ongoing, "base rules restored")
	for folder in [base, drop]:
		for group in ["client", "shared"]:
			var dir: String = folder.path_join(group)
			for file in DirAccess.get_files_at(dir):
				DirAccess.remove_absolute(dir.path_join(file))
			DirAccess.remove_absolute(dir)
	for path in [marker, drop, drop.get_base_dir(), base]:
		DirAccess.remove_absolute(path)
	if not failed:
		print("PASS release ", checks, " checks")
	app.request_exit(1 if failed else 0)

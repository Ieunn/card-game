extends "res://test/roundtrip.gd"

const Store = preload("res://content/json_store.gd")


func configure() -> void:
	no_snapshots = true
	app.link_settings = Store.read("res://data/online.json")
	app.link_settings.endpoint = "wss://127.0.0.1:1/concert"
	app.link_settings.trust = "no-such-test-certificate.crt"


func run() -> void:
	var path := "user://offline_%s.json" % Time.get_ticks_usec()
	app.profile = Boot.Profile.new(app.db, true, path)
	app.home()
	await frames(8)
	check(app.link.state == "config", "reject missing server certificate")
	await tap("online")
	if not check(app.gig.mode == "lesson", "first match opens rehearsal"):
		return
	await tap("skip")
	check(
		app.screen is Boot.Lineup and app.screen.online and app.screen.actions.start.locked,
		"skip to disconnected lobby"
	)
	await tap("back")
	app.profile = Boot.Profile.new(app.db, true, path)
	check(app.profile.soundcheck, "rehearsal flag preserved on disk")
	app.home()
	await frames(1)
	await tap("training")
	if not check(app.screen is Boot.Lineup and not app.screen.online, "skip saved after restart"):
		return
	await tap("start")
	await ready_to_act()
	if not check(app.gig.mode == "play" and app.gig.show.table.opening, "offline deal"):
		return
	await tap("keep")
	await ready_to_act()
	var next = Boot.Profile.new(app.db, true, path)
	check(next.soundcheck and not next.ongoing.is_empty(), "ongoing practice saved")
	app.profile.live = false
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(path + ".bak")
	if not failed:
		print("PASS offline ", checks, " checks")
	app.request_exit(1 if failed else 0)

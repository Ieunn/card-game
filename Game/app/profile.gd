extends RefCounted

const Store = preload("res://content/json_store.gd")
const Wardrobe = preload("res://app/wardrobe.gd")
const USER_PATH := "user://tour.json"
const LEGACY_PATH := "user://tonight.json"
var language := "zh_CN"
var music := .69
var effects := .78
var muted := false
var reduced := false
var fullscreen := false
var level := ""
var opponent := ""
var speed := 0
var selected := 0
var bands := []
var _unavailable := []
var next_first := 0
var ongoing := {}
var shows := []
var path := USER_PATH
var live := false
var _can_rotate := false
var editions := {}
var edition := ""
var wardrobe
var soundcheck := false
var band: Dictionary:
	get:
		return {} if bands.is_empty() else bands[selected]


func _init(db, writable := true, location := USER_PATH, current := {}) -> void:
	live = writable
	path = location
	edition = db.signature
	level = db.rules.default_rival
	next_first = db.rules.starting_player
	var data: Dictionary = current if not current.is_empty() else (Store.read(path) if live else {})
	_can_rotate = not data.is_empty()
	if live and data.is_empty():
		data = Store.read(path + ".bak")
	var legacy := live and data.is_empty() and location == USER_PATH
	if legacy:
		data = Store.read(LEGACY_PATH)
	var box = data.get("collection", {})
	wardrobe = Wardrobe.new(db.shop, box if box is Dictionary else {})
	for k in ["muted", "reduced", "fullscreen", "soundcheck"]:
		if data.get(k) is bool:
			set(k, data[k])
	if db.words.has(data.get("language")):
		language = data.language
	if db.rules.rivals.has(data.get("level")):
		level = data.level
	if data.get("speed") is int:
		speed = clampi(data.speed, 0, db.rules.speeds.size() - 1)
	for k in ["music", "effects"]:
		if data.get(k) is int or data.get(k) is float:
			set(k, clampf(float(data[k]), 0, 1))
	if data.get("bands") is Array:
		var used := {}
		for i in data.bands.size():
			var b = data.bands[i]
			if not b is Dictionary:
				continue
			var k = b.get("preset", "")
			if not k is String or used.has(k):
				continue
			if k != "" and db.sets.has(k) and not b.get("edited", false):
				var lead = b.get("lead")
				b = db.starter(k)
				if not legacy and db.rules.leads.has(lead) and db.compatible(b, lead):
					b.lead = lead
			if bands.size() >= db.rules.set_limit or (k != "" and not db.sets.has(k)) or not db.valid_set(b):
				if b.get("cards") is Array and b.get("lead") is String:
					_unavailable.append(b)
				continue
			if data.get("selected") is int and i == data.selected:
				selected = bands.size()
			if k != "":
				used[k] = true
			bands.append(b)
		if legacy:
			for k in db.sets:
				if not used.has(k) and bands.size() < db.rules.set_limit:
					bands.append(db.starter(k))
	else:
		for k in db.sets:
			if k == db.rules.default_set:
				selected = bands.size()
			bands.append(db.starter(k))
	if rivals().has(data.get("opponent")):
		opponent = data.opponent
	if not data.get("editions") is Dictionary:
		return
	editions = data.editions
	var shelf = editions.get(edition)
	if not shelf is Dictionary:
		return
	if shelf.get("first") in [0, 1]:
		next_first = shelf.first
	if shelf.get("shows") is Array:
		for v in shelf.shows.slice(0, 6):
			var entry := _read_summary(db, v)
			if not entry.is_empty():
				shows.append(entry)
	if validate(db, shelf.get("ongoing"), false):
		ongoing = shelf.ongoing


static func validate(db, t: Variant, finished: bool) -> bool:
	if not t is Dictionary or not t.get("moves") is Array:
		return false
	var match_data: Dictionary = db.engine.Restore(t, -1, false)
	if match_data.is_empty() or (match_data.table.winner >= 0) != finished:
		return false
	if finished:
		t.hearts = match_data.table.hearts.duplicate()
		t.winner = match_data.table.winner
	return true


func rivals() -> Dictionary:
	var out := {}
	var index := 1
	for b in bands:
		if b.has("preset"):
			out[b.preset] = b
			continue
		var key = b.get("rid", "")
		if not key is String or not key.begins_with("~") or not key.substr(1).is_valid_int() or out.has(key):
			while out.has("~" + str(index)):
				index += 1
			key = "~" + str(index)
			b.rid = key
		out[key] = b
	return out


func match_band(band_data: Dictionary) -> int:
	for i in bands.size():
		var b: Dictionary = bands[i]
		if b.cards == band_data.cards and b.lead == band_data.lead:
			return i
	return -1


func remove_band(index: int) -> void:
	if index < 0 or index >= bands.size():
		return
	if rivals().keys()[index] == opponent:
		opponent = ""
	bands.remove_at(index)
	if selected == index:
		selected = 0
	elif selected > index:
		selected -= 1
	save()


static func _read_summary(db, saved: Variant) -> Dictionary:
	if (
		not saved is Dictionary
		or saved.get("watching", false)
		or not saved.get("winner") is int
		or saved.winner not in [0, 1]
	):
		return {}
	if saved.has("moves"):
		saved = saved.duplicate(true)
		if not validate(db, saved, true):
			return {}
		saved.leads = [saved.bands[0].lead, saved.bands[1].lead]
	for key in ["leads", "hearts"]:
		if not saved.get(key) is Array or saved[key].size() != 2:
			return {}
	for i in 2:
		if not db.rules.leads.has(saved.leads[i]) or not saved.hearts[i] is int or saved.hearts[i] < 0:
			return {}
	return _summary(saved, saved.get("online") == true)


static func _summary(t: Dictionary, online: bool) -> Dictionary:
	return {"leads": t.leads.duplicate(), "hearts": t.hearts.duplicate(), "winner": t.winner, "online": online}


func record(show, online: bool) -> void:
	if show.table.winner < 0:
		return
	shows.push_front(_summary(show.table, online))
	shows.resize(mini(shows.size(), 6))


func snapshot() -> Dictionary:
	rivals()
	editions[edition] = {"first": next_first, "shows": shows, "ongoing": ongoing}
	var data: Dictionary = {"editions": editions, "collection": wardrobe.export_data(), "bands": bands + _unavailable}
	for k in [
		"muted",
		"music",
		"effects",
		"fullscreen",
		"reduced",
		"speed",
		"level",
		"opponent",
		"language",
		"selected",
		"soundcheck"
	]:
		data[k] = get(k)
	return data


func save() -> void:
	var data := snapshot()
	if not live:
		return
	if Store.write(path, data, _can_rotate) == OK:
		_can_rotate = true
	else:
		push_warning("Could not save the local collection")

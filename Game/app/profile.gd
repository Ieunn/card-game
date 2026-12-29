extends RefCounted

const Store = preload("res://content/json_store.gd")
const Wardrobe = preload("res://app/wardrobe.gd")
const USER_PATH := "user://tour.json"
const OPTIONS := ["language", "music", "effects", "muted", "reduced", "fullscreen", "soundcheck", "speed"]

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
var next_first := 0
var ongoing := {}
var shows := []
var path := USER_PATH
var live := false
var rules: String
var wardrobe
var soundcheck := false
var band: Dictionary:
	get:
		return {} if bands.is_empty() else bands[selected]


func _init(db, writable := true, location := USER_PATH, current := {}) -> void:
	live = writable
	path = location
	rules = db.signature
	var data := current
	if live and data.is_empty():
		data = Store.read(path)
	for key in OPTIONS:
		if data.has(key):
			set(key, data[key])
	wardrobe = Wardrobe.new(db.shop, data.get("collection", {}))
	level = data.level if db.rules.rivals.has(data.get("level")) else db.rules.default_rival
	speed = clampi(speed, 0, db.rules.speeds.size() - 1)
	next_first = data.get("next_first", db.rules.starting_player)
	if data.has("bands"):
		for i in data.bands.size():
			var b: Dictionary = data.bands[i]
			if b.has("preset") and not b.get("edited", false):
				if not db.sets.has(b.preset):
					continue
				b = db.starter(b.preset)
			if db.valid_set(b):
				if i == data.selected:
					selected = bands.size()
				bands.append(b)
			if bands.size() == db.rules.set_limit:
				break
	else:
		for id in db.sets:
			if id == db.rules.default_set:
				selected = bands.size()
			bands.append(db.starter(id))
	if rivals().has(data.get("opponent")):
		opponent = data.opponent
	if data.get("rules") == rules:
		shows = data.shows
		ongoing = data.ongoing


func rivals() -> Dictionary:
	var out := {}
	for b in bands:
		if b.has("preset"):
			out[b.preset] = b
		else:
			if not b.has("rid"):
				b.rid = "~" + str(randi())
			out[b.rid] = b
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


func record(show, online: bool) -> void:
	var t: Dictionary = show.table
	shows.push_front({"leads": t.leads, "hearts": t.hearts, "winner": t.winner, "online": online})
	shows.resize(mini(shows.size(), 6))


func snapshot() -> Dictionary:
	rivals()
	var data := {
		"bands": bands,
		"selected": selected,
		"level": level,
		"opponent": opponent,
		"next_first": next_first,
		"collection": wardrobe.export_data(),
		"rules": rules,
		"shows": shows,
		"ongoing": ongoing
	}
	for key in OPTIONS:
		data[key] = get(key)
	return data


func save() -> void:
	if live and Store.write(path, snapshot()) != OK:
		push_warning("Could not save the local collection")

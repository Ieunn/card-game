extends RefCounted

const Catalog = preload("res://content/catalog.gd")
const Show = preload("res://core/show.gd")
const USER_PATH := "user://tonight.json"

var language := "zh_CN"
var music := .7
var effects := .8
var muted := false
var reduced := false
var speed := 0
var fullscreen := false
var rival := ""
var debut := true
var next_first := 0
var shows := []
var ongoing := {}
var live := true
var path := USER_PATH
var shelves := {}
var edition := ""


func _init(db, writable := true, location := USER_PATH) -> void:
	path = location
	edition = db.signature
	live = writable
	rival = db.rules.default_rival
	next_first = db.rules.starting_player
	if not live:
		return
	if not FileAccess.file_exists(path) and FileAccess.file_exists(path + ".bak"):
		DirAccess.rename_absolute(path + ".bak", path)
	if not FileAccess.file_exists(path):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary and FileAccess.file_exists(path+".bak"):
		data = JSON.parse_string(FileAccess.get_file_as_string(path+".bak"))
	if not data is Dictionary:
		return
	Catalog.normalize(data)
	for field in ["muted","reduced","fullscreen"]:
		if data.get(field) is bool:
			set(field, data[field])
	if db.words.has(data.get("language")):
		language = data.language
	if db.rules.rivals.has(data.get("rival")):
		rival = data.rival
	for field in ["music","effects"]:
		if data.get(field) is float or data.get(field) is int:
			set(field,clampf(data[field],0,1))
	if data.get("speed") is int:
		speed = clampi(data.speed,0,db.rules.speeds.size()-1)
	var current: Dictionary = data
	if data.get("editions") is Dictionary:
		shelves = data.editions
		current = shelves[edition] if shelves.get(edition) is Dictionary else {}
	if current.get("debut") is bool:
		debut = current.debut
	if db.rules.alternate and current.get("next_first") is int and current.next_first in [0,1]:
		next_first = current.next_first
	if current.get("shows") is Array:
		for ticket in current.shows.slice(0,6):
			var item := _restore(db,ticket,true)
			if not item.is_empty():
				shows.append(item)
	ongoing = _restore(db,current.get("ongoing"),false)


func _restore(db, value:Variant, complete:bool) -> Dictionary:
	if not value is Dictionary or not Show.valid_ticket(db,value):
		return {}
	var show = Show.new(db,value.seed,value.rival,value.opening,value)
	if not show.restore(value) or (show.table.winner>=0) != complete:
		return {}
	if complete:
		return _recording(show,value.get("watching")==true)
	return show.ticket()


func save() -> void:
	if not live:
		return
	var data := {}
	shelves[edition] = {"shows":shows,"ongoing":ongoing,"debut":debut,"next_first":next_first}
	data.editions = shelves
	for field in ["language","muted","music","effects","reduced","fullscreen","speed","rival"]:
		data[field] = get(field)
	var f := FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not f:
		return
	f.store_string(JSON.stringify(data))
	f.close()
	if FileAccess.file_exists(path):
		if DirAccess.rename_absolute(path,path+".bak") != OK:
			return
	if DirAccess.rename_absolute(path+".tmp",path) == OK and FileAccess.file_exists(path+".bak"):
		DirAccess.remove_absolute(path+".bak")


func _recording(show, watching: bool) -> Dictionary:
	var ticket: Dictionary = show.ticket()
	ticket.winner = show.table.winner
	ticket.hearts = show.table.hearts.duplicate()
	ticket.watching = watching
	return ticket


func record(show, watching: bool) -> void:
	var ticket := _recording(show,watching)
	if not shows.is_empty() and shows[0]==ticket:
		return
	shows.push_front(ticket)
	shows.resize(mini(shows.size(),6))
	save()

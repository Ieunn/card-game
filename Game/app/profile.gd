extends RefCounted

const Show = preload("res://core/show.gd")
const Catalog = preload("res://content/catalog.gd")
const USER_PATH := "user://tonight.json"
var language := "zh_CN"
var music := .69
var effects := .78
var muted := false
var reduced := false
var fullscreen := false
var level := ""
var opponent := ""
var rival_lead := ""
var speed := 0
var selected := 0
var bands := []
var next_first := 0
var ongoing := {}
var shows := []
var path := USER_PATH
var live := false
var editions := {}
var edition := ""
var band:Dictionary:
	get: return bands[selected]


func _init(db,writable:=true,location:=USER_PATH) -> void:
	live=writable
	path=location
	edition=db.signature
	level=db.rules.default_rival
	next_first=db.rules.starting_player
	for k in db.sets:
		if k==db.rules.default_set: selected=bands.size()
		bands.append(db.starter(k))
	if not live: return
	var data = _read(path)
	if data.is_empty(): data=_read(path+".bak")
	if data.is_empty(): return
	for k in ["muted","reduced","fullscreen"]:
		if data.get(k) is bool: set(k,data[k])
	if db.words.has(data.get("language")): language=data.language
	if db.rules.rivals.has(data.get("level")): level=data.level
	if db.rules.leads.has(data.get("rival_lead")): rival_lead=data.rival_lead
	if data.get("speed") is int: speed=clampi(data.speed,0,db.rules.speeds.size()-1)
	for k in ["music","effects"]:
		if data.get(k) is int or data.get(k) is float: set(k,clampf(float(data[k]),0,1))
	if data.get("bands") is Array:
		# A prebuilt album follows balance patches. Player edits travel with the player.
		for b in data.bands:
			if not db.valid_set(b): continue
			if db.sets.has(b.get("preset")):
				var j:int = db.sets.keys().find(b.preset)
				if b.get("edited")==true: bands[j]=b
				else: bands[j].lead=b.lead
			elif bands.size()<db.rules.set_limit and b.has("name"):
				bands.append(b)
	if rivals().has(data.get("opponent")): opponent=data.opponent
	if data.get("selected") is int: selected=clampi(data.selected,0,bands.size()-1)
	if not data.get("editions") is Dictionary: return
	editions=data.editions
	var shelf=editions.get(edition)
	if not shelf is Dictionary: return
	if shelf.get("first") in [0,1]: next_first=shelf.first
	if shelf.get("shows") is Array:
		for v in shelf.shows.slice(0,6):
			if validate(db,v,true): shows.append(v)
	if validate(db,shelf.get("ongoing"),false): ongoing=shelf.ongoing


static func _read(file:String) -> Dictionary:
	if not FileAccess.file_exists(file): return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(file))
	return Catalog.normalize(data) if data is Dictionary else {}


static func validate(db,t:Variant,finished:bool) -> bool:
	if not Show.valid_header(db,t): return false
	var match_data := Show.new(db,t,false)
	if not match_data.restore(t) or (match_data.table.winner>=0)!=finished: return false
	if finished:
		t.hearts=match_data.table.hearts.duplicate()
		t.winner=match_data.table.winner
	return true


# A local deck keeps its identity when renamed or when an earlier album is deleted.
func rivals() -> Dictionary:
	var out:={}
	var index:=1
	for b in bands:
		if b.has("preset"):
			out[b.preset]=b
			continue
		var key=b.get("rid","")
		if not key is String or not key.begins_with("~") or not key.substr(1).is_valid_int() or out.has(key):
			while out.has("~"+str(index)): index+=1
			key="~"+str(index)
			b.rid=key
		out[key]=b
	return out


func match_band(band_data:Dictionary) -> int:
	for i in bands.size():
		var b:Dictionary=bands[i]
		if b.cards==band_data.cards and b.lead==band_data.lead:
			return i
	return -1


func remove_band(index:int) -> void:
	if index<0 or index>=bands.size() or bands[index].has("preset"): return
	if bands[index].get("rid","")==opponent: opponent=""
	bands.remove_at(index)
	if selected==index: selected=0
	elif selected>index: selected-=1
	save()


func record(show,watching:bool) -> void:
	var t:Dictionary=show.ticket()
	t.hearts=show.table.hearts.duplicate()
	t.winner=show.table.winner
	t.watching=watching
	if not shows.is_empty() and shows.front()==t: return
	shows.push_front(t)
	shows.resize(mini(shows.size(),6))


func save() -> void:
	rivals()
	if not live: return
	editions[edition]={"first":next_first,"shows":shows,"ongoing":ongoing}
	var data:Dictionary={"editions":editions}
	for k in ["muted","music","effects","fullscreen","reduced","speed","level","opponent","rival_lead","language","bands","selected"]:
		data[k]=get(k)
	var f:=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not f: return
	f.store_string(JSON.stringify(data))
	f.close()
	if FileAccess.file_exists(path):
		if DirAccess.rename_absolute(path,path+".bak")!=OK: return
	if DirAccess.rename_absolute(path+".tmp",path)==OK and FileAccess.file_exists(path+".bak"):
		DirAccess.remove_absolute(path+".bak")

extends RefCounted

const Validation = preload("res://content/validation.gd")
const LANGUAGES := ["zh_CN","en"]
var folder := ""
var locale := "zh_CN"
var words := {}
var cards := {}
var rules := {}
var sets := {}
var mix := {}
var tempo := {}
var issues := []
var signature := ""
var pools := {}
var random_tracks := []
var triggers := {}
var tags := {}


func _init(override: String = "") -> void:
	folder = override
	if folder == "" and not OS.has_feature("editor"):
		folder = OS.get_executable_path().get_base_dir().path_join("data")
	_read(folder)
	if not issues.is_empty() and folder != "":
		var problem := "Check data in %s\n%s" % [folder,"\n".join(issues)]
		push_warning(problem)
		var f := FileAccess.open("user://config.log",FileAccess.WRITE)
		if f: f.store_string(problem)
		folder = ""
		_read("")
	assert(issues.is_empty(),str(issues))


static func normalize(x:Variant) -> Variant:
	if x is Dictionary:
		for key in x:
			x[key] = normalize(x[key])
	elif x is Array:
		for i in x.size():
			x[i] = normalize(x[i])
	elif x is float and x == floor(x):
		return int(x)
	return x


func _file(dir:String, stem:String) -> Dictionary:
	var p := dir.path_join(stem+".json")
	if dir=="" or not FileAccess.file_exists(p):
		p = "res://data/"+stem+".json"
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(p).trim_prefix("\ufeff"))!=OK or not json.data is Dictionary:
		issues.append("%s (%d) %s" % [p,json.get_error_line(),json.get_error_message()])
		return {}
	return normalize(json.data)


func _read(dir:String) -> void:
	issues.clear()
	for lang in LANGUAGES:
		words[lang] = _file("",lang)
		if dir != "" and FileAccess.file_exists(dir.path_join(lang+".json")):
			words[lang].merge(_file(dir,lang),true)
	cards = _file(dir,"cards")
	sets = _file(dir,"sets")
	rules = _file(dir,"show")
	tempo = _file(dir,"tempo")
	mix = _file(dir,"mix")
	if issues.is_empty(): issues.append_array(Validation.check(self))
	if issues.is_empty(): _check_lines()
	if not issues.is_empty(): return
	pools = {"all":[], "singer":[], "record":[]}
	triggers.clear()
	tags.clear()
	random_tracks.clear()
	var content := []
	for id in cards.keys() + rules.leads.keys():
		var d:Dictionary = cards[id] if cards.has(id) else rules.leads[id]
		triggers[id] = {}
		tags[id] = []
		for fx in d.effects:
			var trigger:String = fx.get("on","sing")
			if not triggers[id].has(trigger): triggers[id][trigger] = []
			triggers[id][trigger].append(fx)
			tags[id].append(fx.op)
		content.append([id,d.cost,d.get("value",0),d.get("target",""),d.effects])
		if cards.has(id):
			pools.all.append(id)
			if d.has("value"):
				pools.singer.append(id)
			else:
				pools.record.append(id)
				if not tags[id].has("spin") and not tags[id].has("repeat"):
					random_tracks.append(id)
	for key in ["schema","deck_size","copies","stage_size","start_stage","opening","hand_limit","draw","goal","start_beats","maximum","gifts","bonus_draw","effects_limit"]:
		content.append(rules[key])
	signature = str(hash(JSON.stringify(content)))


func _check_lines() -> void:
	var original:=locale
	for language in LANGUAGES:
		locale=language
		for id in cards.keys()+rules.leads.keys():
			var text:=line(id)
			if text.contains("{") or text.contains("}"):
				issues.append(language+".act."+id+" has an unknown number")
	locale=original


func subset(pool:String="all", price:int=-1) -> Array:
	if price < 0: return pools[pool]
	var list := []
	for id in pools[pool]:
		if cards[id].cost==price: list.append(id)
	return list


func say(key:String, data:Dictionary={}) -> String:
	var phrase:String = words[locale].get(key,words.zh_CN.get(key,""))
	return phrase if data.is_empty() else phrase.format(data)


func name_of(id:String) -> String:
	return say("card."+id if cards.has(id) else id)


func line(id:String) -> String:
	var args := {}
	var d:Dictionary = cards[id] if cards.has(id) else rules.leads[id]
	for i in d.effects.size():
		for k in d.effects[i]:
			var n = d.effects[i][k]
			if n is int:
				var key:String=k + (str(i+1) if i>0 else "")
				args[key] = number(n)
				args[key+"_s"] = "" if n==1 else "s"
	return say("act."+id,args)


func number(n:int) -> String:
	var digits := say("digits")
	return digits[n] if n>=0 and n<digits.length() else str(n)


func valid_set(band:Variant) -> bool:
	return Validation.valid_set(band,cards,rules)


func title(band:Dictionary) -> String:
	if sets.has(band.get("remix_of")): return say("copy.title",{"title":say("set."+band.remix_of)})
	return band.get("name",say("set."+band.get("preset","")))


func starter(id:String) -> Dictionary:
	var band:Dictionary = sets[id].duplicate(true)
	band.preset = id
	return band


func by_cost(a:String,b:String) -> bool:
	return cards[a].cost < cards[b].cost if cards[a].cost!=cards[b].cost else pools.all.find(a)<pools.all.find(b)

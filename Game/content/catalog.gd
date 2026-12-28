extends RefCounted

const Validation = preload("res://content/validation.gd")
const DEFAULT = "res://data"
const LANGUAGES = ["zh_CN", "en"]

var rules: Dictionary
var mix: Dictionary
var tempo: Dictionary
var cards: Dictionary
var words: Dictionary
var pools: Dictionary
var supports := {}
var savers := {}
var families := {}
var locale := "zh_CN"
var issues: Array = []
var folder := ""
var signature := ""


func _init(override: String = "") -> void:
	folder = override
	if folder.is_empty() and not OS.has_feature("editor"):
		folder = OS.get_executable_path().get_base_dir().path_join("data")
	_read_all(folder)
	if not issues.is_empty() and folder != "":
		var message := "Check game data in %s\n%s" % [folder, "\n".join(issues)]
		push_warning(message)
		var log_file := FileAccess.open("user://config.log", FileAccess.WRITE)
		if log_file:
			log_file.store_string(message)
		folder = ""
		_read_all("")
	assert(issues.is_empty(), str(issues))


func _read_all(dir: String) -> void:
	issues.clear()
	words.clear()
	for lang in LANGUAGES:
		words[lang] = _file("",lang)
		if not dir.is_empty() and FileAccess.file_exists(dir.path_join(lang + ".json")):
			words[lang].merge(_file(dir,lang),true)
	cards = _file(dir, "cards")
	rules = _file(dir, "show")
	tempo = _file(dir, "tempo")
	mix = _file(dir, "mix")
	if issues.is_empty():
		issues.append_array(Validation.check(rules,cards,words))
		issues.append_array(Validation.presentation(tempo,mix,cards))
	if not issues.is_empty():
		return
	pools.clear()
	supports.clear()
	savers.clear()
	families.clear()
	for id in cards:
		var pool: String = cards[id].pool
		if not pools.has(pool):
			pools[pool] = []
		pools[pool].append(id)
		families[id] = []
		for fx in cards[id].effects:
			if fx.op == "support":
				supports[id] = fx
				families[id].append(fx.kind)
			elif fx.op == "bank":
				savers[id] = fx.n
				families[id].append("duet")
			elif fx.op == "guest":
				families[id].append("guest")
			elif fx.op in ["join","hand"]:
				families[id].append("crowd")
			elif fx.op in ["steal","bonus"]:
				families[id].append("duet")
			if fx.has("chance"):
				families[id].append("coin")
	signature = rules_id()


# Preserve card order, which determines how a saved seed deals its cards.
# Mixing, artwork, translations and computer preferences can change freely.
func rules_id() -> String:
	var data := {}
	for k in ["schema","hand","seats","rounds","applause","starting_player","opening_supports","second_supports","first_show"]:
		data[k] = rules[k]
	var deck := []
	for id in cards:
		deck.append([id,cards[id].pool,cards[id].effects])
	return str(hash(JSON.stringify([data,deck])))


static func normalize(value: Variant) -> Variant:
	if value is Dictionary:
		for k in value:
			value[k] = normalize(value[k])
	elif value is Array:
		for i in value.size():
			value[i] = normalize(value[i])
	elif value is float and value == floor(value):
		return int(value)
	return value


func _file(dir: String, stem: String) -> Dictionary:
	var file := stem + ".json"
	var p := dir.path_join(file)
	if dir.is_empty() or not FileAccess.file_exists(p):
		p = DEFAULT.path_join(file)
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(p).trim_prefix("\ufeff")) != OK or not parser.data is Dictionary:
		issues.append("%s (%s) %s" % [p, parser.get_error_line(), parser.get_error_message()])
		return {}
	return normalize(parser.data)


func say(key: String, data: Dictionary = {}) -> String:
	var tpl: String = words[locale].get(key, words.zh_CN.get(key, ""))
	return tpl if data.is_empty() else tpl.format(data)


func name_of(id: String) -> String:
	return say("card." + id)


func number(n: int) -> String:
	var digits: String = say("digits")
	return digits[n] if n >= 0 and n < digits.length() else str(n)


func counted(key: String, n: int, data: Dictionary = {}) -> String:
	var form := key + ".many"
	data["n"] = number(n)
	if n==2 and words[locale].has(key+".twice"):
		return say(key+".twice",data)
	return say(form if n > 1 and words[locale].has(form) else key, data)


func saved_line(id: String, amount: int, singing := false) -> String:
	var args := {"bank":number(amount),"n":number(savers[id])}
	return say("act."+id+(".live" if singing else ".held"),args)


func line(id: String) -> String:
	var args := {}
	var effects: Array = cards[id].effects
	for i in effects.size():
		for k in ["n", "offer", "chance"]:
			if effects[i].has(k):
				var v: Variant = effects[i][k]
				if k == "chance":
					v = "%d%%" % roundi(100 * v)
				else:
					v = number(int(v))
				args[k + (str(i + 1) if i > 0 else "")] = v
	if effects[0].has("n"):
		return counted("act." + id, effects[0].n, args)
	return say("act." + id, args)

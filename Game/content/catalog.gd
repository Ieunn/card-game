extends RefCounted

const Store = preload("res://content/json_store.gd")
const Validation = preload("res://content/validation.gd")
const LANGUAGES := ["zh_CN", "en"]
var folder := ""
var locale := "zh_CN"
var words := {}
var cards := {}
var rules := {}
var sets := {}
var shop := {}
var mix := {}
var lesson := {}
var tempo := {}
var issues := []
var signature := ""
var pools := {}
var random_tracks := []
var triggers := {}
var tags := {}
var skills := {}
var opening_singers := []
var position_cards := {}
var selection_cache := {}


func _init(override: String = "", strict := false) -> void:
	folder = override
	if not strict and folder == "" and not OS.has_feature("editor"):
		folder = OS.get_executable_path().get_base_dir().path_join("data")
	_read(folder)
	if strict:
		return
	if not issues.is_empty() and folder != "":
		var problem := "Check data in %s\n%s" % [folder, "\n".join(issues)]
		push_warning(problem)
		var f := FileAccess.open("user://config.log", FileAccess.WRITE)
		if f:
			f.store_string(problem)
		folder = ""
		_read("")
	assert(issues.is_empty(), str(issues))
	var lesson_file := folder.path_join("soundcheck.json")
	if folder != "" and FileAccess.file_exists(lesson_file):
		lesson = _file(folder, "soundcheck")
	if not Validation.lesson(self, lesson):
		lesson = _file("", "soundcheck")
		if not Validation.lesson(self, lesson):
			lesson = {}


func _file(dir: String, stem: String) -> Dictionary:
	var p := dir.path_join(stem + ".json")
	if dir == "" or not FileAccess.file_exists(p):
		p = "res://data/" + stem + ".json"
	return Store.read(p, issues)


func _read(dir: String) -> void:
	issues.clear()
	for lang in LANGUAGES:
		words[lang] = _file("", lang)
		if dir != "" and FileAccess.file_exists(dir.path_join(lang + ".json")):
			words[lang].merge(_file(dir, lang), true)
	cards = _file(dir, "cards")
	sets = _file(dir, "sets")
	shop = _file(dir, "shop")
	rules = _file(dir, "show")
	skills = {}
	for field in ["leads", "talents"]:
		if rules.get(field) is Dictionary:
			skills.merge(rules[field])
		else:
			issues.append("show." + field)
	tempo = _file("", "tempo")
	if dir != "" and FileAccess.file_exists(dir.path_join("tempo.json")):
		tempo.merge(_file(dir, "tempo"), true)
	mix = _file(dir, "mix")
	if issues.is_empty():
		issues.append_array(Validation.check(self))
	if issues.is_empty():
		_check_lines()
	if not issues.is_empty():
		return
	pools = {"all": [], "singer": [], "record": []}
	opening_singers.clear()
	position_cards.clear()
	selection_cache.clear()
	triggers.clear()
	tags.clear()
	random_tracks.clear()
	var content := []
	for id in cards.keys() + skills.keys():
		var d: Dictionary = cards[id] if cards.has(id) else skills[id]
		triggers[id] = {}
		tags[id] = []
		for fx in d.effects:
			var trigger: String = fx.get("on", "sing")
			if not triggers[id].has(trigger):
				triggers[id][trigger] = []
			triggers[id][trigger].append(fx)
			tags[id].append(fx.op)
			if fx.get("to") in ["left", "right", "neighbors", "ends"]:
				position_cards[id] = true
		content.append(
			[id, d.cost, d.get("value", 0), d.get("target", ""), d.effects, d.get("genre", ""), d.get("talents", [])]
		)
		if cards.has(id):
			pools.all.append(id)
			if d.has("value"):
				pools.singer.append(id)
				if not d.has("genre"):
					opening_singers.append(id)
			else:
				pools.record.append(id)
				if not tags[id].has("spin") and not tags[id].has("repeat"):
					random_tracks.append(id)
	for key in [
		"schema",
		"solo_round",
		"deck_size",
		"copies",
		"stage_size",
		"start_stage",
		"opening",
		"hand_limit",
		"draw",
		"goal",
		"start_beats",
		"maximum",
		"gifts",
		"bonus_draw",
		"effects_limit"
	]:
		content.append(rules[key])
	signature = JSON.stringify(content).sha256_text()


func _check_lines() -> void:
	var original := locale
	for language in LANGUAGES:
		locale = language
		for id in cards.keys() + skills.keys():
			var text := line(id)
			if text.contains("{") or text.contains("}"):
				issues.append(language + ".act." + id + " has an unknown number")
	locale = original


func subset(pool: String = "all", price: int = -1) -> Array:
	if price < 0:
		return pools[pool]
	var list := []
	for id in pools[pool]:
		if cards[id].cost == price:
			list.append(id)
	return list


func allowed(id: String, lead: String) -> bool:
	if not cards.has(id) or not rules.leads.has(lead):
		return false
	return not cards[id].has("genre") or cards[id].genre == rules.leads[lead].genre


func compatible(band: Dictionary, lead: String) -> bool:
	for id in band.cards:
		if not allowed(id, lead):
			return false
	return true


func candidates(lead: String, pool: String, price := -1) -> Array:
	var k := lead + "/" + pool + "/" + str(price)
	if not selection_cache.has(k):
		var items: Array = random_tracks if pool == "spins" else subset(pool, price)
		selection_cache[k] = items.filter(func(id): return allowed(id, lead))
	return selection_cache[k]


func say(key: String, data: Dictionary = {}) -> String:
	var phrase: String = words[locale].get(key, words.zh_CN.get(key, ""))
	return phrase if data.is_empty() else phrase.format(data)


func name_of(id: String) -> String:
	if rules.talents.has(id):
		return say("skill." + id)
	return say("card." + id if cards.has(id) else id)


func line(id: String) -> String:
	var args := {}
	var d: Dictionary = cards[id] if cards.has(id) else skills[id]
	for i in d.effects.size():
		for k in d.effects[i]:
			var n = d.effects[i][k]
			if n is int:
				var key: String = k + (str(i + 1) if i > 0 else "")
				args[key] = number(n)
				args[key + "_s"] = "" if n == 1 else "s"
				if k == "n":
					var form := "count.once" if n == 1 else "count.twice" if n == 2 else "count.more"
					args[key + "_times"] = say(form, {"n": args[key]})
	return say("act." + id, args)


func number(n: int) -> String:
	var digits := say("digits")
	return digits[n] if n >= 0 and n < digits.length() else str(n)


func valid_set(band: Variant) -> bool:
	return Validation.valid_set(band, cards, rules)


func title(band: Dictionary) -> String:
	if sets.has(band.get("remix_of")):
		return say("copy.title", {"title": say("set." + band.remix_of)})
	return band.get(
		"name",
		say("set." + band.preset) if sets.has(band.get("preset")) else say("their.band", {"lead": say(band.lead)})
	)


func portrait_of(lead: String, look: Dictionary = {}) -> String:
	var id = look.get("outfit", "")
	if shop.packs.has(id) and shop.packs[id].type == "outfit":
		return shop.packs[id].art[lead]
	return rules.leads[lead].portrait


func dress(band: Dictionary, look: Dictionary) -> Dictionary:
	var out := band.duplicate(true)
	out.style = look.duplicate()
	return out


func starter(id: String) -> Dictionary:
	var band: Dictionary = sets[id].duplicate(true)
	band.preset = id
	return band


func by_cost(a: String, b: String) -> bool:
	return cards[a].cost < cards[b].cost if cards[a].cost != cards[b].cost else pools.all.find(a) < pools.all.find(b)

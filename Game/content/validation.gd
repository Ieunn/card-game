extends RefCounted

const Rules = preload("res://Bridge/RuleBridge.cs")


static func num(d: Dictionary, key: String, lo: int, hi: int) -> bool:
	return d.get(key) is int and d[key] >= lo and d[key] <= hi


static func lesson(db, data: Dictionary) -> bool:
	if not db.sets.has(data.get("band")) or not db.sets.has(data.get("rival")):
		return false
	if not num(data, "seed", 0, 2147483647) or not num(data, "beats", 1, db.rules.maximum):
		return false
	for key in ["hands", "needed", "rounds"]:
		if not data.get(key) is Array or data[key].size() != 2:
			return false
	for s in 2:
		if not data.hands[s] is Array or data.hands[s].size() > db.rules.hand_limit:
			return false
		if not data.rounds[s] is int or data.rounds[s] < 0:
			return false
		if not data.needed[s] is int or data.needed[s] < 1:
			return false
	if not data.get("next") is Array or not data.get("rival_script") is Array or not data.get("pauses") is Array:
		return false
	for id in data.hands[0] + data.hands[1] + data.next:
		if not db.cards.has(id):
			return false
	for step in data.rival_script:
		if not step is Array or step.is_empty():
			return false
		if step[0] == "pass":
			continue
		if step.size() != 2 or step[0] not in ["stage", "hand"] or not db.cards.has(step[1]):
			return false
	for delay in data.pauses:
		if not typeof(delay) in [TYPE_INT, TYPE_FLOAT] or delay < 0 or delay > 10:
			return false
	return true


static func effect(f: Variant) -> bool:
	return Rules.new().ValidEffect(f)


static func check(db) -> Array:
	var r: Dictionary = db.rules
	var issues := []
	if not num(r, "starting_player", 0, 1) or not num(r, "set_limit", db.sets.size(), 200):
		return ["show"]
	if not r.get("speeds") is Array or r.speeds.is_empty():
		return ["show.speeds"]
	for v in r.speeds:
		if typeof(v) not in [TYPE_FLOAT, TYPE_INT] or v <= 0 or v > 8:
			return ["show.speeds"]
	for key in db.sets:
		for lang in db.words:
			if not db.words[lang].get("set." + key) is String:
				return [lang + ".set." + key]
	for key in r.genres:
		if not r.genres[key] is String or not Color.html_is_valid(r.genres[key]):
			return ["genre." + key]
		for lang in db.words:
			if not db.words[lang].has("genre." + key):
				return ["missing genre name"]
	for key in r.talents:
		if not db.cards.has(r.talents[key].get("art")):
			return ["talent " + key]
	for key in db.skills:
		for lang in db.words:
			if not db.words[lang].get("skill." + key) is String:
				return [lang + ".skill." + key]
	for key in r.rivals:
		for lang in db.words:
			if not db.words[lang].get(key) is String:
				return [lang + "." + key]
	if not num(db.shop, "tickets", 0, 10000) or not db.shop.get("packs") is Dictionary or db.shop.packs.is_empty():
		return ["shop"]
	for sku in db.shop.packs:
		var item = db.shop.packs[sku]
		if (
			not sku.is_valid_identifier()
			or not item is Dictionary
			or not num(item, "price", 0, 10000)
			or item.get("type") not in ["outfit", "sleeve"]
			or not item.get("art") is Dictionary
		):
			return ["shop." + sku]
		if not item.get("accent") is String or not Color.html_is_valid(item.accent):
			return ["shop." + sku]
		for field in r.leads.keys() if item.type == "outfit" else ["cover"]:
			if not item.art.get(field) is String or not item.art[field].is_valid_filename():
				return ["shop." + sku]
	var mixer: Dictionary = db.mix
	if (
		not mixer.get("clips") is Dictionary
		or not mixer.get("playlist") is Array
		or mixer.playlist.is_empty()
		or not typeof(mixer.get("bed")) in [TYPE_INT, TYPE_FLOAT]
	):
		return ["mix"]
	for name in mixer.playlist:
		if not mixer.clips.has(name):
			return ["mix." + str(name)]
	if not mixer.get("bpm", {}) is Dictionary:
		return ["mix.bpm"]
	for key in mixer.get("bpm", {}):
		if typeof(mixer.bpm[key]) not in [TYPE_FLOAT, TYPE_INT] or mixer.bpm[key] <= 0:
			return ["mix.bpm." + key]
	for key in mixer.clips:
		if not key.is_valid_filename() or key.begins_with("."):
			return ["mix." + key]
		if not typeof(mixer.clips[key]) in [TYPE_FLOAT, TYPE_INT]:
			return ["mix." + key]
	for k in [
		"start",
		"deal",
		"enter",
		"play",
		"present",
		"encore",
		"exit",
		"score",
		"spin",
		"skill",
		"swap",
		"heads",
		"choice",
		"think",
		"change",
		"finale",
		"beat",
		"climax",
		"big_finish",
		"clutch_margin",
		"tune_brake",
		"tune_hold",
		"peek"
	]:
		if typeof(db.tempo.get(k)) not in [TYPE_FLOAT, TYPE_INT] or db.tempo[k] <= 0:
			issues.append("tempo." + k)
	for key in db.cards.keys() + db.skills.keys():
		var is_card: bool = db.cards.has(key)
		var c: Dictionary = db.cards[key] if is_card else db.skills[key]
		if not mixer.clips.has(c.get("sound")):
			return ["sound." + key]
		var art = c.get("art" if is_card else "portrait")
		if not art is String or not art.is_valid_filename() or art.begins_with("."):
			return ["art." + key]
		if is_card and (not c.get("accent") is String or not Color.html_is_valid(c.accent)):
			return ["accent." + key]
		for lang in db.words:
			for k in ["act." + key, "card." + key if is_card else "skill." + key if r.talents.has(key) else key]:
				if not db.words[lang].get(k) is String:
					issues.append(lang + "." + k)
	for lang in db.words:
		for k in db.words[lang]:
			if not db.words[lang][k] is String:
				return [lang + "." + k]
	return issues

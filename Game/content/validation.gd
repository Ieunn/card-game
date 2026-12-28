extends RefCounted

const OPS := ["join", "guest", "hand", "echo", "bonus", "steal", "support", "bank"]
const FAMILIES := ["duet","guest","crowd","coin"]
const TARGETS := ["left", "right", "both", "far", "random", "pick", "all"]
const CONDITIONS := ["always", "behind", "edge", "middle", "ahead", "tied", "duet", "alone", "full"]


static func check(spec: Dictionary, cards: Dictionary, words: Dictionary) -> Array:
	var errors := []
	if not spec.has_all(["seats", "hand", "rounds", "first_show", "applause", "rivals", "starting_player", "alternate", "retry_songs", "opening_supports", "second_supports", "default_rival", "autoplay", "speeds", "schema","ai"]):
		return ["show.json: required key missing"]
	for k in ["rounds", "applause", "hand", "seats"]:
		if not spec[k] is int or spec[k] < 1:
			return ["show.json: " + k]
	if not spec.alternate is bool or not spec.retry_songs is int or spec.retry_songs<1:
		return ["show.json: alternate or retry_songs"]
	if spec.schema != 2 or spec.rounds>32:
		return ["show.json: schema or rounds"]
	for key in ["opening_supports","second_supports"]:
		if not spec[key] is int or spec[key]<0 or spec[key]>5:
			return ["show.json: "+key]
	if not spec.speeds is Array or spec.speeds.is_empty():
		return ["show.json: speeds"]
	for speed in spec.speeds:
		if not _numeric(speed) or speed<=0 or speed>8:
			return ["show.json: speeds"]
	if not spec.ai is Dictionary or not spec.ai.get("value") is Dictionary:
		return ["show.json: ai"]
	for k in ["win","hold","opening","closing","store","wobble"]:
		if not _numeric(spec.ai.get(k)):
			return ["show.json: ai." + k]
	if not spec.ai.get("appeal",{}) is Dictionary:
		return ["show.json: ai.appeal"]
	for family in spec.ai.get("appeal",{}):
		if family not in FAMILIES or not _numeric(spec.ai.appeal[family]):
			return ["show.json: ai.appeal." + family]
	for op in OPS:
		if not _numeric(spec.ai.value.get(op)):
			return ["show.json: ai.value." + op]
	if spec.hand not in [3, 4, 5] or spec.seats not in [3, 4, 5] or spec.starting_player not in [0, 1]:
		return ["show.json: hand, seats or starting_player"]
	if not spec.rivals is Dictionary or spec.rivals.size()>5 or not spec.default_rival is String or not spec.autoplay is String or not spec.rivals.has_all([spec.default_rival, spec.autoplay]):
		return ["show.json: rivals"]
	for k in spec.rivals:
		var r = spec.rivals[k]
		if not r is Dictionary or not r.has_all(["portrait","trials","noise","leave","build","style","favor"]):
			return ["show.json: rivals." + k]
		if not r.trials is int or r.trials < 1 or r.trials > 100:
			return ["show.json: trials"]
		if not _asset_key(r.portrait) or r.style not in FAMILIES:
			return ["show.json: rivals." + k + " portrait or taste"]
		for lang in words:
			if not words[lang].has_all([k,"mood."+k,"motto."+k]):
				return [lang+".json: " + k]
		if not r.get("forecasts",0) is int or r.get("forecasts",0)<0 or r.get("forecasts",0)>24 or not _numeric(r.get("flair",0)):
			return ["show.json: rivals." + k + " forecasts or flair"]
		if r.get("forecasts",0)>0:
			for key in ["candidates","responses"]:
				if not r.get(key) is int or r[key]<1 or r[key]>25:
					return ["show.json: rivals." + k + "." + key]
			if not _numeric(r.get("read")):
				return ["show.json: rivals."+k+".read"]
		for field in ["noise","leave","build","favor"]:
			if not _numeric(r[field]):
				return ["show.json: " + field]
	var counts := {}
	for key in cards:
		var c = cards[key]
		if not c is Dictionary or not c.has_all(["pool", "effects", "art", "sound", "accent"]):
			return ["cards.json: " + key]
		if not c.effects is Array or not _asset_key(c.pool) or key.is_empty() or c.effects.is_empty() or c.effects.size() > 10:
			return ["cards.json: effects or pool " + key]
		for field in ["art","sound","accent"]:
			if not c[field] is String or c[field].is_empty():
				return ["cards.json: " + field + " " + key]
		if not _asset_key(c.sound) or not _asset_key(c.art):
			return ["cards.json: art/sound " + key]
		if not Color.html_is_valid(c.accent):
			errors.append("cards.json: accent " + key)
		counts[c.pool] = counts.get(c.pool, 0) + 1
		for lang in words:
			if not words[lang].has_all(["card." + key, "act." + key]):
				errors.append(lang + ".json: " + key)
	for lang in words:
		for key in words[lang]:
			if not words[lang][key] is String:
				errors.append(lang + ".json: " + key)
	if counts.get("house", 0) < spec.hand * 2 + spec.seats:
		errors.append("cards.json: not enough musicians")
	for key in cards:
		for effect in cards[key].effects:
			if not _valid_effect(effect, counts):
				errors.append("cards.json: %s %s" % [key, effect])
			elif effect.op in ["support","bank"]:
				if cards[key].pool != "house" or cards[key].effects.size()!=1:
					errors.append("cards.json: "+key+" needs its own house card")
				if effect.op=="bank":
					for lang in words:
						if not words[lang].has_all(["act."+key+".live","act."+key+".held"]):
							errors.append(lang+".json: "+key+" held/live")
	var first = spec.first_show
	if not first is Dictionary or not first.get("enabled") is bool or not first.has_all(["hands","stage"]) or not first.stage is Array or not first.hands is Array or first.hands.size() != 2 or not first.hands[0] is Array or not first.hands[1] is Array:
		errors.append("show.json: first_show")
	else:
		var seen := {}
		for group in [first.stage, first.hands[0], first.hands[1]]:
			for key in group:
				if not key is String or not cards.has(key) or cards[key].pool!="house" or seen.has(key):
					errors.append("show.json: invalid or duplicate opening card " + str(key))
				seen[key] = true
	return errors


static func _valid_effect(effect: Variant, counts: Dictionary) -> bool:
	if not effect is Dictionary or effect.get("op") not in OPS or effect.get("when", "always") not in CONDITIONS:
		return false
	var chance = effect.get("chance", 1)
	if not (chance is float or chance is int) or not _numeric(chance) or chance < 0 or chance > 1:
		return false
	var n = effect.get("n", 1)
	if not n is int or n <= 0 or n > 99:
		return false
	if effect.op in ["support","bank"] and (effect.has("chance") or effect.has("when")):
		return false
	if effect.get("when") in ["duet","alone","full"] and effect.op!="bonus":
		return false
	match effect.op:
		"join": return effect.get("who") in TARGETS
		"hand": return effect.get("who") in ["random", "pick", "all"] and effect.get("exchange",false) is bool
		"support":
			if effect.get("kind") not in FAMILIES:
				return false
			if effect.kind=="crowd":
				return counts.has(effect.get("pool")) and effect.pool!="house" and effect.has("n")
			return effect.has("n") and (effect.kind!="duet" or n>=2)
		"guest": return counts.has(effect.get("pool")) and effect.pool!="house" and effect.get("offer") is int and effect.offer > 0 and effect.offer <= 5
		"bonus", "steal", "bank": return effect.has("n")
	return true


static func _asset_key(value:Variant) -> bool:
	return value is String and not value.is_empty() and value.is_valid_filename() and not value.begins_with(".")


static func _numeric(value:Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))


static func presentation(tempo:Dictionary, mix:Dictionary, cards:Dictionary) -> Array:
	if not tempo.has_all(["intro","think","think_watch","duet","voice","coin","echo","extra","choice","decide","finale","close","anticipate","backing","encore","opening","bow"]):
		return ["tempo.json: required key missing"]
	for k in tempo:
		if not _numeric(tempo[k]) or tempo[k]<0 or tempo[k]>60:
			return ["tempo.json: " + k]
	if not tempo.encore is int or tempo.encore<1:
		return ["tempo.json: encore"]
	if not mix.has_all(["clips","menu","shows","bed"]) or not mix.clips is Dictionary or not mix.shows is Array or mix.shows.is_empty() or not _numeric(mix.bed):
		return ["mix.json: clips, menu, shows or bed"]
	for k in mix.clips:
		if not _asset_key(k) or not _numeric(mix.clips[k]):
			return ["mix.json: clips." + k]
	if mix.has("bpm"):
		if not mix.bpm is Dictionary:
			return ["mix.json: bpm"]
		for k in mix.bpm:
			if not _numeric(mix.bpm[k]) or mix.bpm[k]<=0:
				return ["mix.json: bpm." + k]
	for track in mix.shows + [mix.menu]:
		if not track is String or not mix.clips.has(track):
			return ["mix.json: unknown track " + str(track)]
	for key in cards:
		if cards[key] is Dictionary and not mix.clips.has(cards[key].get("sound")):
			return ["cards.json: sound " + key]
	return []

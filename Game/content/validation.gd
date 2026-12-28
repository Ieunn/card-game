extends RefCounted

const TRIGGERS := [
	"sing", "arrival", "exit", "farewell", "record", "coin", "tails", "encore", "held", "wait_exit", "debut"
]
const OPS := [
	"gain",
	"draw",
	"steal",
	"beats",
	"discount",
	"return",
	"exit",
	"choose",
	"spin",
	"summon",
	"echo",
	"chorus",
	"revive",
	"lucky",
	"grow",
	"cash",
	"repeat",
	"bounce",
	"copy",
	"finals",
	"boost",
	"cut",
	"swap",
	"raise",
	"tune",
	"gift",
	"scout",
	"remaster"
]
const SELECTORS := ["", "pick", "duo", "all", "others", "oldest", "neighbors", "left", "right", "ends", "random_other"]
const TARGETS := ["", "stage", "pair", "history", "opposing", "stage_any", "played", "past", "ends"]


static func valid_set(b: Variant, cards: Dictionary, rules: Dictionary) -> bool:
	if not b is Dictionary or not b.get("lead") is String or not rules.leads.has(b.lead):
		return false
	if not rules.leads[b.lead] is Dictionary or not rules.leads[b.lead].get("genre") is String:
		return false
	if not b.get("cards") is Array or b.cards.size() != rules.deck_size:
		return false
	if b.has("name") and (not b.name is String or b.name.strip_edges() == "" or b.name.length() > 24):
		return false
	if b.has("style") and not b.style is Dictionary:
		return false
	if b.has("preset") and not b.preset is String:
		return false
	if b.has("cover") and not cards.has(b.cover):
		return false
	if b.has("remix_of") and not b.remix_of is String:
		return false
	var counts := {}
	for id in b.cards:
		if (
			not id is String
			or not cards.has(id)
			or not cards[id] is Dictionary
			or cards[id].has("genre") and cards[id].genre != rules.leads[b.lead].genre
		):
			return false
		counts[id] = counts.get(id, 0) + 1
		if counts[id] > rules.copies:
			return false
	return true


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
	if not f is Dictionary or not f.get("op") in OPS:
		return false
	if f.get("on", "sing") not in TRIGGERS or f.get("to", "") not in SELECTORS:
		return false
	if not f.get("when", "") in ["", "third", "first", "behind", "pair", "solo", "full", "empty"]:
		return false
	if not f.get("per", "") in ["", "stage", "played", "musicians", "others", "big", "hand"]:
		return false
	if not f.get("pool", "all") in ["singer", "record", "all"]:
		return false
	for k in ["flip", "price", "less", "n", "min_cost"]:
		if f.has(k) and not num(f, k, 0, 20):
			return false
	if (
		(
			f.op
			in [
				"draw",
				"gain",
				"steal",
				"beats",
				"discount",
				"choose",
				"summon",
				"spin",
				"grow",
				"bounce",
				"boost",
				"cut",
				"lucky",
				"gift",
				"scout",
				"remaster",
				"raise",
				"tune"
			]
		)
		and not num(f, "n", 1, 20)
	):
		return false
	if f.has("flip") and f.flip < 1:
		return false
	if f.get("per") == "big" and not f.has("min_cost"):
		return false
	if f.op == "gift" and not f.has("pool"):
		return false
	if f.op == "choose" and (f.n > 4 or not f.has("pool")):
		return false
	if f.op == "summon" and (f.get("pool", "singer") != "singer" or f.get("from", "") not in ["", "deck"]):
		return false
	if f.op == "lucky" and f.get("on") != "tails":
		return false
	if f.get("on") == "tails" and f.op != "lucky":
		return false
	if f.op == "cut" and f.get("on") != "wait_exit":
		return false
	if f.op == "grow" and f.get("on") != "held":
		return false
	if f.op == "return" and f.get("on") != "exit":
		return false
	if f.op == "discount" and not f.get("pool") in ["singer", "record"]:
		return false
	return true


static func check(db) -> Array:
	var r: Dictionary = db.rules
	var issues := []
	for k in [
		"schema",
		"deck_size",
		"copies",
		"stage_size",
		"start_stage",
		"opening",
		"hand_limit",
		"draw",
		"goal",
		"maximum",
		"effects_limit",
		"starting_player",
		"set_limit"
	]:
		if not num(r, k, 0, 200):
			return ["show." + k]
	if not (
		r.stage_size in [3, 4, 5]
		and r.start_stage <= r.stage_size
		and r.opening in [3, 4, 5]
		and r.deck_size >= 2 * r.opening
		and r.deck_size <= 20
		and r.hand_limit >= r.opening
		and r.hand_limit <= 9
		and r.copies > 0
		and r.maximum > 0
		and r.maximum <= 8
		and r.draw > 0
		and r.goal > 0
		and r.starting_player <= 1
		and r.effects_limit > 0
	):
		return ["show: invalid table dimensions"]
	for k in ["start_beats", "bonus_draw", "gifts"]:
		if not r.get(k) is Array or r[k].size() != 2:
			return ["show." + k]
	for i in 2:
		if not r.start_beats[i] is int or r.start_beats[i] < 1 or r.start_beats[i] > r.maximum:
			return ["show.start_beats"]
		if not r.gifts[i] is Array or not r.bonus_draw[i] is int or r.bonus_draw[i] < 0:
			return ["show.gifts"]
		if r.opening + r.gifts[i].size() + r.bonus_draw[i] > r.hand_limit:
			return ["show.hand_limit"]
		for id in r.gifts[i]:
			if not db.cards.has(id):
				return ["show.gifts"]
	if not r.get("leads") is Dictionary or r.leads.is_empty() or r.leads.size() > 5:
		return ["show.leads"]
	if (
		not r.get("rivals") is Dictionary
		or r.rivals.size() > 5
		or not r.rivals.has(r.get("default_rival"))
		or not r.rivals.has(r.get("autoplay"))
	):
		return ["show.rivals"]
	if not r.get("speeds") is Array or r.speeds.is_empty():
		return ["show.speeds"]
	for v in r.speeds:
		if typeof(v) not in [TYPE_FLOAT, TYPE_INT] or v <= 0 or v > 8:
			return ["show.speeds"]
	if not db.sets.has(r.get("default_set")) or r.set_limit < db.sets.size():
		return ["show.default_set"]
	for id in db.cards.keys() + r.leads.keys() + db.sets.keys() + r.rivals.keys():
		if not id is String or not id.is_valid_identifier():
			return ["id " + str(id)]
	for key in db.sets:
		for lang in db.words:
			if not db.words[lang].get("set." + key) is String:
				return [lang + ".set." + key]
		if not valid_set(db.sets[key], db.cards, r):
			issues.append("sets." + key)
	if not num(r, "solo_round", 1, 99) or not r.get("genres") is Dictionary or not r.get("talents") is Dictionary:
		return ["show.solo_round"]
	for key in r.genres:
		if not r.genres[key] is String or not Color.html_is_valid(r.genres[key]):
			return ["genre." + key]
		for lang in db.words:
			if not db.words[lang].has("genre." + key):
				return ["missing genre name"]
	for key in r.leads:
		var hero = r.leads[key]
		if (
			not hero is Dictionary
			or not r.genres.has(hero.get("genre"))
			or not hero.get("talents") is Array
			or hero.talents.size() != 2
		):
			return ["lead " + key]
		for id in hero.talents:
			if not r.talents.has(id) or not r.talents[id] is Dictionary or not db.cards.has(r.talents[id].get("art")):
				return ["talent " + key]
	for key in db.skills:
		if db.cards.has(key) or not db.skills[key] is Dictionary or not key.is_valid_identifier():
			return ["lead " + key]
		for lang in db.words:
			if not db.words[lang].get("skill." + key) is String:
				return [lang + ".skill." + key]
	for key in r.rivals:
		for lang in db.words:
			if not db.words[lang].get(key) is String:
				return [lang + "." + key]
		var bot = r.rivals[key]
		if (
			not bot is Dictionary
			or not bot.get("sets") is Array
			or bot.sets.is_empty()
			or not num(bot, "trials", 1, 12)
			or not num(bot, "depth", 1, 3)
			or not typeof(bot.get("noise")) in [TYPE_FLOAT, TYPE_INT]
		):
			return ["rivals." + key]
		for item in bot.sets:
			if not db.sets.has(item):
				issues.append("rivals." + key + "/" + str(item))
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
	var units := 0
	var tracks := 0
	for key in db.cards.keys() + db.skills.keys():
		var is_card: bool = db.cards.has(key)
		var c = db.cards[key] if is_card else db.skills[key]
		if not c is Dictionary:
			return ["cards." + key]
		if not is_card and c.has("value"):
			return ["lead." + key + ".value"]
		if (
			not num(c, "cost", 0, r.maximum)
			or not c.get("target", "") in TARGETS
			or not c.get("effects") is Array
			or not mixer.clips.has(c.get("sound"))
		):
			return ["cards." + key]
		var art = c.get("art" if is_card else "portrait")
		if not art is String or not art.is_valid_filename() or art.begins_with("."):
			return ["art." + key]
		if is_card:
			if c.has("genre") and not r.genres.has(c.genre):
				return ["genre " + key]
			if not c.get("accent") is String or not Color.html_is_valid(c.accent):
				return ["accent." + key]
			if c.has("value"):
				if not num(c, "value", 1, 99):
					return ["value." + key]
				if not c.has("genre"):
					units += 1
			else:
				tracks += 1
		for fx in c.effects:
			if not effect(fx):
				return ["effects." + key]
			if fx.get("to", "") in ["pick", "duo"] and c.get("target", "") not in ["stage", "pair"]:
				return ["target." + key]
			if fx.op == "repeat" and c.get("target") != "history":
				return ["history." + key]
		for lang in db.words:
			for k in ["act." + key, "card." + key if is_card else "skill." + key if r.talents.has(key) else key]:
				if not db.words[lang].get(k) is String:
					issues.append(lang + "." + k)
	if units < maxi(2, r.start_stage) or tracks < 1:
		issues.append("pool size")
	for lang in db.words:
		for k in db.words[lang]:
			if not db.words[lang][k] is String:
				return [lang + "." + k]
	return issues

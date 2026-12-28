extends SceneTree

const Store = preload("res://content/json_store.gd")
const Catalog = preload("res://content/catalog.gd")
const Show = preload("res://core/show.gd")
const Dealer = Show.Dealer
const Reference = preload("res://test/reference.gd")
var db
var rng := RandomNumberGenerator.new()


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var count := int(args[0]) if args.size() > 0 else 6
	var start := int(args[1]) if args.size() > 1 else 146
	var left: String = args[2] if args.size() > 2 else "groove"
	var right: String = args[3] if args.size() > 3 else left
	var mode: String = args[4] if args.size() > 4 else "base"
	db = Catalog.new()
	var overrides: Dictionary = {}
	if args.size() > 6:
		overrides = Store.normalize(JSON.parse_string(args[6]))
		for id in overrides.get("stats", {}):
			var c: Dictionary = db.cards[id] if db.cards.has(id) else db.rules.leads[id]
			var p: Dictionary = overrides.stats[id]
			for field in p:
				if field == "n":
					c.effects[0].n = p.n
				else:
					c[field] = p[field]
		for id in overrides.get("lists", {}):
			db.sets[id].cards = Array(overrides.lists[id].split(" "))
		for key in overrides:
			if key in db.rules:
				db.rules[key] = overrides[key]
	var out := FileAccess.open(args[5], FileAccess.WRITE) if args.size() > 5 else null
	if args.size() > 5 and not out:
		printerr("Cannot open output ", args[5])
		quit(1)
		return
	var begin := Time.get_ticks_msec()
	var pools: Array = db.sets.keys()
	if mode not in ["base", "curve", "mirror", "mix", "trial"]:
		printerr("Unknown arena mode ", mode)
		quit(1)
		return
	var trial: Dictionary = overrides.get("trial", {})
	var focus := pools.find(trial.get("id"))
	if mode == "trial" and (focus < 0 or not trial.get("cards") is Array):
		printerr("Trial deck missing")
		quit(1)
		return
	for index in count:
		var j := start + index
		if mode == "trial":
			j = start + posmod(focus - start, pools.size()) + index * pools.size()
		var v := j % pools.size()
		var w := floori(j / float(pools.size())) % pools.size()
		var seed_value := j * 17 + 961
		var a: Dictionary = db.starter(pools[v])
		var b: Dictionary = db.starter(pools[w])
		if mode == "trial":
			a.cards = trial.cards.duplicate()
		if mode == "mirror":
			b = a.duplicate(true)
		if mode == "curve":
			a.cards = recompose(a.cards, seed_value, a.lead)
		if mode == "mix":
			rng.seed = seed_value
			for band in [a, b]:
				var list: Array = []
				for i in db.rules.copies:
					list.append_array(db.candidates(band.lead, "all"))
				for n in range(list.size() - 1, 0, -1):
					var j := rng.randi_range(0, n)
					var swap = list[n]
					list[n] = list[j]
					list[j] = swap
				band.cards = list.slice(0, db.rules.deck_size)
		if not db.valid_set(a) or not db.valid_set(b):
			printerr("Invalid band ", a.preset, " ", b.preset)
			quit(1)
			return
		for first in 2:
			var h := Show.pairing(db, seed_value, a, db.rules.default_rival, pools[w], first)
			h.bands[1] = b
			var result := run_one(h, left, right)
			if result.is_empty():
				quit(1)
				return
			result.build = db.signature
			result.mode = mode
			result.levels = [left, right]
			result.modified = not overrides.is_empty()
			if out:
				out.store_line(JSON.stringify(result))
			else:
				print(result)
	if out:
		out.close()
	print("ARENA ", count * 2, " games ", mode, " ", Time.get_ticks_msec() - begin, "ms")
	quit(0)


# Keep every position, beat cost and card type, replace only identities.
func recompose(source: Array, seed_value: int, lead: String) -> Array:
	rng.seed = seed_value
	var out := []
	for id in source:
		var kind := "singer" if db.cards[id].has("value") else "record"
		var choices := []
		for key in db.candidates(lead, kind, db.cards[id].cost):
			for copy in db.rules.copies - out.count(key):
				choices.append(key)
		out.append(choices[rng.randi_range(0, choices.size() - 1)])
	return out


func run_one(h: Dictionary, l: String, r: String) -> Dictionary:
	var duel := Show.new(db, h, false, l, r)
	for a in 2:
		var style: String = [l, r][a]
		if style in ["random", "rush_now", "efficient", "planner"]:
			duel.bots[a] = Reference.new(db, style)
	var stats := {
		"seed": h.seed,
		"l": h.bands[0].preset,
		"r": h.bands[1].preset,
		"leads": [h.bands[0].lead, h.bands[1].lead],
		"first": h.first,
		"p": [0, 0],
		"s": [0, 0],
		"b": [0, 0],
		"d": [0, 0],
		"skill": [0, 0],
		"best": [0, 0],
		"reply": [0, 0],
		"draw": [0, 0],
		"many": [0, 0],
		"max": 0,
		"refills": 0,
		"limit": 0,
		"frequent": {},
		"other": [0, 0],
		"stale": [0, 0],
		"plays": [],
		"neutral": [0, 0],
		"borrowed": [0, 0],
		"behind": [0, 0],
		"forecast": [0, 0]
	}
	stats.placed = [0, 0]
	stats.mature = [0, 0]
	stats.talents = ["", ""]
	stats.lucky = [0, 0]
	stats.expensive = [0, 0]
	stats.school = [0, 0]
	var t: Dictionary = duel.table
	var stage := []
	var sources := {}
	var before := [0, 0]
	while t.winner < 0 and duel.moves.size() < 200:
		var m := duel.plan()
		var who: int = t.side
		var name := ""
		var slot := ""
		var from_stage := false
		if m[0] == "play":
			if m[1] == 0:
				stats.skill[who] += 1
				name = t.skills[who]
				if t.leads[who] != name:
					stats.mature[who] += 1
				slot = "h"
			else:
				var c := Dealer.card(t, m[1])
				name = c.id
				stats.p[who] += 1
				from_stage = t.stage.has(c)
				if from_stage:
					slot = "s"
					stats.s[who] += 1
					if m[1] in stage:
						stats.reply[who] += 1
					if sources.get(m[1], -1) == 1 - who:
						stats.borrowed[who] += 1
					if sources.get(m[1], -1) == -1:
						stats.neutral[who] += 1
				else:
					slot = "m" if db.cards[c.id].has("value") else "r"
					if name not in t.lists[who]:
						stats.other[who] += 1
					if slot == "r":
						stats.d[who] += 1
					if db.cards[name].cost >= 4:
						stats.expensive[who] += 1
					if db.cards[name].has("genre"):
						stats.school[who] += 1
					if m.size() == 4:
						stats.placed[who] += 1
				if name not in stats.frequent:
					stats.frequent[name] = 0
				stats.frequent[name] += 1
			stats.many[who] = maxi(stats.many[who], t.played + int(m[1] != 0))
		if m[0] == "pass":
			stats.b[who] += t.beats
			if t.played == 0 and not t.used:
				stats.stale[who] += 1
			stats.behind[1 - who] = maxi(stats.behind[1 - who], t.hearts[who] - t.hearts[1 - who])
		before = t.hearts.duplicate()
		if not duel.act(m):
			printerr("Illegal ", m, h.seed)
			return {}
		if duel.solver.steps >= db.rules.effects_limit:
			stats.limit += 1
		if m[0] == "play":
			if duel.solver.fired.has("random"):
				stats.lucky[who] += 1
			var delta: int = t.hearts[who] - before[who] + before[1 - who] - t.hearts[1 - who]
			stats.max = maxi(stats.max, delta)
			stats.plays.append([t.turn, slot, name, delta])
			for artist in t.stage:
				if not sources.has(artist.uid):
					sources[artist.uid] = who
		if m[0] in ["pass", "open"]:
			stage = t.stage.map(func(b): return b.uid)
			# Opening performers and refills belong to neither player.
			for uid in stage:
				if not sources.has(uid):
					if m[0] == "pass" and uid == stage.front():
						stats.refills += 1
					sources[uid] = -1
		if m[0] == "pick":
			if m[1] in db.rules.talents:
				stats.talents[who] = m[1]
			else:
				stats.draw[who] += 1
		if (
			t.beats < 0
			or t.stage.size() > db.rules.stage_size
			or t.hands[0].size() > db.rules.hand_limit
			or t.hands[1].size() > db.rules.hand_limit
		):
			printerr("Bad state ", h.seed, " ", m)
			return {}
	if t.winner < 0:
		printerr("Endless show ", h.seed)
		return {}
	stats.forecast = [duel.bots[0].calls, duel.bots[1].calls]
	stats.best = t.peak
	stats.score = t.hearts
	stats.w = t.winner
	stats.turns = t.turn + 1
	stats.actions = duel.moves.size()
	return stats

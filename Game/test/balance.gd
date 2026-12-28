extends SceneTree

const Catalog = preload("res://content/catalog.gd")
const Show = preload("res://core/show.gd")

var db
var args: PackedStringArray


func _init() -> void:
	args = OS.get_cmdline_user_args()
	db = Catalog.new()
	var count := int(args[0]) if not args.is_empty() else 80
	var policy := args[1] if args.size() > 1 else "groove"
	var trials := int(args[2]) if args.size() > 2 else 2
	var start_at := int(args[3]) if args.size() > 3 else 100
	if args.size() > 4:
		db.rules.goal = int(args[4])
	if args.size() > 5:
		db.rules.autoplay = args[5]
	else:
		db.rules.autoplay = policy
	for flag in [false,true]:
		db.rules.encore.enabled = flag
		var result = bench(count, start_at, policy, trials)
		print(JSON.stringify(result))
	quit()


func inc(dict: Dictionary, key: String) -> void:
	dict[key] = dict.get(key, 0) + 1


func bench(count: int, first_seed: int, policy:String, trials: int) -> Dictionary:
	var keys := {"turns":0, "sweeps":0, "points":0, "choices":0, "voices":0, "coin":0, "guest":0, "shifts":0, "one_way":0, "blowout":0, "close":0, "behind_won":0, "ahead_ends":0, "won_first":0, "answers":0, "swung":0}
	var played := {}
	var teamed := {}
	var length := []
	var first_won := []
	var initial := Time.get_ticks_msec()
	for seq in count:
		var show = Show.new(db, first_seed + seq, policy)
		var first_leader := -1
		var last_leader := -1
		var old_lead := ""
		var changes := 0
		var swept := false
		var sweep_side := -1
		while show.table.winner < 0:
			show.autoplay(trials)
			var song = show.song
			var side: int = song.side
			if song.full() and song.after.winner < 0:
				keys.sweeps += 1
				if not swept:
					swept = true
					sweep_side = side
			keys.points += song.hearts[side] - song.before.hearts[side]
			keys.voices += song.voices
			keys.turns += 1
			keys.choices += song.choices.size()
			inc(played,song.lead)
			inc(teamed,song.before.stage[song.seat])
			for event in song.events:
				if event.type == "coin": keys.coin += 1
				if event.type == "voice" and event.actor.zone == "guest": keys.guest += 1
			if song.before.stage[song.seat] == old_lead:
				keys.answers += 1
			old_lead = song.lead
			show.commit()
			if show.table.turn % 2 == 0:
				var scores: Array = show.table.hearts
				var front := 0 if scores[0] > scores[1] else 1 if scores[1] > scores[0] else -1
				if show.table.turn == 2:
					first_leader = front
				if front >= 0:
					if last_leader >= 0 and last_leader != front:
						changes += 1
					last_leader = front
			if show.table.turn > 100:
				printerr("Did not finish: ", first_seed + seq)
				quit(1)
				return {}
		var winner: int = show.table.winner
		if winner == db.rules.starting_player:
			keys.won_first += 1
		if first_leader >= 0:
			keys.ahead_ends += 1
			if winner != first_leader:
				keys.behind_won += 1
		if changes > 0:
			keys.shifts += 1
		if sweep_side >= 0:
			first_won.append(1 if winner == sweep_side else 0)
		var gap: int = db.rules.goal - show.table.hearts[1-winner]
		if gap > db.rules.goal * 0.35: keys.blowout += 1
		if gap <= 6: keys.close += 1
		length.append(show.table.turn)
	length.sort()
	return {"seed":first_seed, "matches":count,"policy": db.rules.autoplay + "/" + policy, "trials":trials, "goal":db.rules.goal, "reward":db.rules.encore.enabled, "stats":keys, "median":length[count / 2], "range":[length[0],length[-1]], "played":played,"picked":teamed,"first_sweep":[first_won.count(1),first_won.size()],"ms":Time.get_ticks_msec()-initial}

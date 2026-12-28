extends SceneTree

# Mirror the decision policy on both sides. In the last two groups only the
# initial pairing is random on one side. Mid-song choices use the same policy.
const Catalog = preload("res://content/catalog.gd")
const Show = preload("res://core/show.gd")

var db

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var count := int(args[0]) if args.size() else 240
	var first_seed := int(args[1]) if args.size()>1 else 1200
	var rival := args[2] if args.size()>2 else "groove"
	db = Catalog.new()
	db.rules.autoplay = rival
	for batch in ["debut", "random", "random_first_pairings", "random_second_pairings"]:
		print(JSON.stringify(study(batch, count, first_seed, rival)))
	quit()


func study(batch: String, count: int, first_seed: int, rival: String) -> Dictionary:
	var s := {"matches":count, "batch":batch, "rival":rival, "seed":first_seed, "turns":0,
		"first_wins":0, "after_first_round":[0,0,0], "turns_with_decision":0, "duet_with_previous":0,
		"previous_sings":0, "first_move":{}, "points":[0,0], "late_reversals":0, "last_pair":[0,0]}
	var dice := RandomNumberGenerator.new()
	for i in count:
		dice.seed = (first_seed+i)*29
		var g = Show.new(db, first_seed+i, rival, batch=="debut")
		var last := ""
		while g.table.winner < 0:
			var side: int = g.table.side
			if (side==0 and batch=="random_first_pairings") or (side==1 and batch=="random_second_pairings"):
				g.begin(dice.randi_range(0,db.rules.hand-1),dice.randi_range(0,db.rules.seats-1))
			g.autoplay()
			var song = g.song
			s.turns += 1
			s.points[side] += song.hearts[side]-g.table.hearts[side]
			if not song.choices.is_empty():
				s.turns_with_decision += 1
			if g.table.stage[song.seat]==last:
				s.duet_with_previous += 1
			if g.table.turn == 0:
				var k: String = song.lead
				s.first_move[k] = s.first_move.get(k,0) + 1
			for event in song.events:
				if event.type=="voice" and event.actor.id==last:
					s.previous_sings += 1
					break
			last = song.lead
			g.commit()
			if g.table.turn==2:
				var scores: Array = g.table.hearts
				s.after_first_round[0 if scores[0]>scores[1] else 1 if scores[0]<scores[1] else 2] += 1
		var win: int = g.table.winner
		var prev: Array = g.snapshots[g.table.turn-2].hearts
		s.last_pair[0]+=prev[win]
		s.last_pair[1]+=prev[1-win]
		if prev[win]<prev[1-win]:
			s.late_reversals+=1
		if win == 0:
			s.first_wins += 1
	return s

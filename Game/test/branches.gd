extends SceneTree

const Catalog = preload("res://content/catalog.gd")
const Show = preload("res://core/show.gd")

# Post-game sensitivity check. Only the observed result decides which side
# to revisit. Each branch changes one lead or one partner, then returns both
# seats to the same policies. This is hindsight, not a playable oracle.
var db
var trials := 0
var rows := {}


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	db = Catalog.new()
	var count := int(args[0]) if args.size()>0 else 30
	var start := int(args[1]) if args.size()>1 else 1200
	var rival := args[2] if args.size()>2 else "groove"
	trials = int(args[3]) if args.size()>3 else 0
	db.rules.autoplay = rival
	for k in count:
		var show = Show.new(db,start+k,rival)
		_finish(show)
		_compare(show)
	print(JSON.stringify({"start":start,"n":count,"trials":trials,"bot":rival,"rows":rows}))
	quit()


func _finish(show) -> void:
	while show.table.winner<0:
		show.autoplay(trials)
		show.commit()


func _compare(show) -> void:
	var cut := maxi(show.table.turn-4,0)
	var board: Dictionary = show.snapshots[cut]
	var delta: int = absi(board.hearts[0]-board.hearts[1])
	var group := "tied" if delta==0 else "1-9" if delta<10 else "10-19" if delta<20 else "20+"
	if not rows.has(group):
		rows[group] = {"positions":0,"won":0,"draw":0,"partner":0,"lead":0,"unchanged":0,"examples":[]}
	var bucket: Dictionary = rows[group]
	bucket.positions += 1
	if delta==0: return
	var side := int(board.hearts[1]<board.hearts[0])
	var result: int = show.table.winner
	if result==side:
		bucket.won += 1
		return
	if result==2:
		bucket.draw += 1
		return
	var test = Show.new(db,board.seed,board.rival)
	for kind in ["partner","lead"]:
		for turn in range(show.table.turn-1,cut-1,-1):
			if show.snapshots[turn].side!=side: continue
			var record: Dictionary = show.logbook[turn]
			var before: Dictionary = show.snapshots[turn]
			var original: int = record.seat if kind=="partner" else record.index
			var options: Array = before.stage if kind=="partner" else before.hands[side]
			for target in options.size():
				if target==original: continue
				test.table = before
				test.logbook.clear()
				test.snapshots = [before]
				if not test.begin(record.index if kind=="partner" else target, target if kind=="partner" else record.seat):
					push_error("invalid branch")
					quit(1)
					return
				_finish(test)
				if test.table.winner==side:
					bucket[kind] += 1
					if bucket.examples.size()<3:
						bucket.examples.append([board.seed,board.hearts,turn,options[original],options[target],show.table.hearts,test.table.hearts])
					return
	bucket.unchanged += 1

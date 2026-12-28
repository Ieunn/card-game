extends SceneTree
const Catalog = preload("res://content/catalog.gd")
const Show = preload("res://core/show.gd")
const Song = preload("res://core/song.gd")

var db
var trials := 6


func _init() -> void:
	var args = OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() else 240
	var first := int(args[1]) if args.size()>1 else 1200
	trials = int(args[2]) if args.size()>2 else 6
	db = Catalog.new()
	db.rules.autoplay = "ace"
	for k in ["mirror","crowd","now"]:
		print(JSON.stringify(set_run(k,n,first)))
	quit()


func choose(band, t: Dictionary, policy: String) -> Array:
	var dice := RandomNumberGenerator.new()
	var hand: Array = t.hands[t.side]
	dice.seed = hash([t.stage,t.hearts,hand,t.turn,"test"])
	var best := -INF
	var move := []
	var public := {"hands":[[],[]],"hearts":t.hearts,"side":t.side,"stage":t.stage,"turn":t.turn}
	public.hands[t.side] = hand
	for h in hand.size():
		for j in t.stage.size():
			var v := 0.0
			for q in trials:
				var song = Song.new(db,public,h,j,dice.randi())
				while not song.done:
					song.choose(band.choose(song))
				var gain: int = song.hearts[t.side] - song.hearts[1-t.side] - song.margin
				if policy=="crowd":
					v += song.voices
				else:
					v += gain
			v += dice.randf()*.0001
			if v>best:
				best = v
				move = [h,j]
	return move


func set_run(policy: String, n: int, first: int) -> Dictionary:
	var s := {"policy":policy, "n":0, "first":first, "trials":trials,"wins":[0,0],"starts":[0,0,0],"turns":0,"casts":[0,0],"sweeps":[0,0],"points":[0,0],"peak":0,"gaps":[],"maxima":[],"complete":[],"steps":[],"unresolved":0,"few":0,"fewbig":0,"big":0,"ties":0}
	for i in n:
		for seat in (1 if policy=="mirror" else 2):
			var g = Show.new(db, first+i, "ace")
			s.n += 1
			while g.table.winner < 0:
				var side: int = g.table.side
				var j := 0 if side==seat else 1
				if j==0 and policy!="mirror":
					var pair: Array = choose(g.bands[side],g.table,policy)
					g.begin(pair[0],pair[1])
				g.autoplay(trials)
				var song = g.song
				var gain: int = song.hearts[side]-g.table.hearts[side]
				s.turns += 1
				s.points[j] += gain
				s.casts[j] += song.voices
				if song.full(): s.sweeps[j] += 1
				if gain >= 9: s.big+=1
				if song.voices<=3:
					s.few+=1
					if gain>=9: s.fewbig+=1
				if not song.queue.is_empty() or not song.effects.is_empty(): s.unresolved+=1
				g.commit()
			var t: Dictionary = g.table
			s.wins[0 if seat==t.winner else 1]+=1
			s.starts[t.winner]+=1
			s.gaps.append(absi(t.hearts[0]-t.hearts[1]))
			s.steps.append(t.turn)
			s.maxima.append(t.peak.max())
			s.complete.append(t.hearts[t.winner])
	for k in ["gaps","steps","maxima","complete"]:
		var a: Array = s[k]
		a.sort()
		s[k]=[a[0],a[a.size()/10],a[a.size()/2],a[a.size()*9/10],a[-1],float(a.reduce(func(x,y):return x+y))/a.size()]
	return s

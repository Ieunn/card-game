extends SceneTree

const Catalog = preload("res://content/catalog.gd")
const Show = preload("res://core/show.gd")
const Song = preload("res://core/song.gd")
const Strategy = preload("res://core/strategy.gd")

var db
var trials := 0
var record := false
var results := {}


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var policy := args[0] if args.size() else "mirror"
	var n := int(args[1]) if args.size()>1 else 120
	trials = int(args[2]) if args.size()>2 else 0
	var first := int(args[3]) if args.size()>3 else 1200
	var left := args[4] if args.size()>4 else "ace"
	var right := args[5] if args.size()>5 else left
	record = args.size()>6 and args[6]=="trace"
	db = Catalog.new(args[7] if args.size()>7 else "")
	if db.issues.size()>0:
		quit(1)
		return
	print(JSON.stringify(study(policy,n,first,left,right)))
	quit()


func choose(band, t: Dictionary, policy: String) -> Array:
	var dice := RandomNumberGenerator.new()
	var hand: Array = t.hands[t.side]
	dice.seed = hash([t.stage,t.hearts,hand,t.turn,"test"])
	var best := -INF
	var move := []
	var public := Strategy.public_view(t)
	var kept := 0
	for key in hand:
		if db.supports.has(key):
			kept += 1
	var rolls: int = trials if trials>0 else band.style.trials
	for h in hand.size():
		for j in t.stage.size():
			var v := 0.0
			for q in rolls:
				var song = Song.new(db,public,h,j,dice.randi())
				while not song.done:
					song.choose(band.choose(song))
				var gain: int = song.hearts[t.side] - song.hearts[1-t.side] - song.margin
				if policy=="crowd":
					v += song.voices
				else:
					v += gain
			# Simple habits. Draft at most one or two hand powers early and
			# keep them until the last song. Otherwise take the best immediate swing.
			if t.played[t.side]<db.rules.rounds-1 and policy not in ["now","crowd"]:
				if db.supports.has(hand[h]): v -= 1200*rolls
				var target: String = t.stage[j]
				if db.supports.has(target):
					if policy in ["one","two"] and kept<(1 if policy=="one" else 2):
						v += 500*rolls
					if policy.begins_with("rush_"):
						if kept<1: v += 500*rolls
						if target==policy.trim_prefix("rush_"): v += 600*rolls
			v += dice.randf()*.0001
			if v>best:
				best = v
				move = [h,j]
	return move


static func labels(db_ref, ids: Array) -> String:
	var a := []
	for id in ids: a.append(db_ref.name_of(id))
	return " ".join(a)


func study(policy: String, n: int, first: int, left: String, right: String) -> Dictionary:
	var s := {"policy":policy,"left":left,"right":right,"n":0,"first":first,"trials":trials,"wins":[0,0,0],"starts":[0,0,0],"turns":0,"casts":[0,0],"sweeps":[0,0],"points":[0,0],"gaps":[],"maxima":[],"complete":[],"steps":[],"few":0,"fewbig":0,"big":0,"reversals":0,"leads":{},"peaks":{},"recruits":{},"duets":0,"boosts":{},"draft":{},"builds":{},"alone":0,"repeat":0,"sticky":0,"drought":0,"choices":0,"endpoints":[],"start_power":{},"locked":[0,0],"wins_from_10":0,"down_10":0,"flip":0,"stale":0,"prior_pair":0,"runs":{},"first_role":{},"choices_per_show":[],"biggest":[],"both":{},"played_cards":{},"pressure":[],"lost_same":0,"locked_behind_25":0,"no_play":0,"late_flips":0,"offered":{},"held":{},"turns_with_lead":{},"openings":{},"biggest_lead":{},"collected":{}}
	for i in n:
		for seat in (1 if policy in ["mirror","debut"] else 2):
			db.rules.autoplay = left if seat==0 else right
			var g = Show.new(db,first+i,right if seat==0 else left,policy=="debut")
			# Hold sampling, dice and playing style fixed for paired comparisons.
			if policy in ["ignore_band","ignore_reply"]:
				var band = g.bands[seat]
				band.style = band.style.duplicate(true)
				band.scout.style = band.style
				if policy=="ignore_band":
					band.style.build = 0
				else:
					band.style.leave = 0
					band.style.forecasts = 0
			var owned := [{},{}]
			var best := [0,0]
			var loud := ["",""]
			var count := 0
			var formation := []
			for id in g.table.stage:
				if id in db.supports:
					count+=1
					formation.append(id)
			formation.sort()
			var role := ["",""]
			var activations := [[],[]]
			var invites := 0
			var big_moment := [0,0]
			var previous := ""
			var high_run := [0,0]
			var run := [0,0]
			var last_used := ["",""]
			var last_taken := ["",""]
			var still := 0
			s.n += 1
			if record: print("--- ",i+first," ",db.rules.autoplay," / ",g.table.rival)
			while g.table.winner < 0:
				var side: int = g.table.side
				var j := 0 if side==seat else 1
				if j==0 and policy not in ["pair","mirror","debut","ignore_band","ignore_reply"]:
					var pair: Array = choose(g.bands[side],g.table,policy)
					g.begin(pair[0],pair[1])
				g.autoplay(trials)
				var song = g.song
				var gain: int = song.hearts[side]-g.table.hearts[side]
				var k: String = song.prize
				var powers: Array = song.triggered.duplicate()
				for id in g.table.stage:
					s.offered[id]=s.offered.get(id,0)+1
				for id in g.table.hands[side]:
					s.held[id]=s.held.get(id,0)+1
				var hand_cores := 0
				for id in song.supports: hand_cores += song.supports[id].size()
				var ss := str(hand_cores)
				if not s.collected.has(ss): s.collected[ss]=[0,0]
				s.collected[ss][0]+=1
				s.collected[ss][1]+=gain
				var includes_mochi: bool = song.lead=="mochi" or "mochi"==k
				if song.before.stage.has("mochi") and not includes_mochi: includes_mochi = song.before.stage.find("mochi") in song.called
				var includes := "hand" if includes_mochi else "other"
				if not s.turns_with_lead.has(includes): s.turns_with_lead[includes]=[0,0,0,0]
				var line: Array = s.turns_with_lead[includes]
				line[0]+=1
				line[1]+=gain
				if gain>=15: line[2]+=1
				if gain>=24: line[3]+=1
				invites+=song.choices.size()
				for id in powers:
					if db.supports.has(id) and id not in activations[side]:
						activations[side].append(id)
				if k in db.supports and role[side]=="":
					role[side] = k
				if gain>=big_moment[side]:
					big_moment[side] = gain
				for id in [song.lead]+[k]+song.guests+song.backup:
					s.played_cards[id] = s.played_cards.get(id,0)+1
				if song.lead in db.savers: powers.append(song.lead)
				if record:
					print("%2d  %s  %s  |  %s   %s + %s    +%d (%d)  %s %s   %s" % [g.table.turn+1,song.hearts,labels(db,g.table.stage),labels(db,g.table.hands[side]),db.name_of(song.lead),db.name_of(k),gain,song.voices,labels(db,powers),labels(db,song.guests),g.table.bank])
				if last_used[side]==k:
					s.stale+=1
					if last_taken[side]==song.lead: s.prior_pair+=1
					run[side]+=1
					high_run[side]=maxi(high_run[side],run[side])
				else:
					run[side] = 0
				last_taken[side] = k
				last_used[side] = song.lead
				if previous==k: s.repeat+=1
				previous = song.lead
				s.leads[song.lead] = s.leads.get(song.lead,0)+1
				s.recruits[k] = s.recruits.get(k,0)+1
				if k in db.supports or k in db.savers:
					if not owned[side].has(k):
						owned[side][k]=0
				if g.table.played[side]==0: s.draft[k]=s.draft.get(k,0)+1
				for h in powers:
					if owned[side].has(h): owned[side][h]+=1
					s.boosts[h]=s.boosts.get(h,0)+1
				if gain>best[side]:
					best[side]=gain
					loud[side] = "+".join(powers) if powers else "-"
				s.turns += 1
				s.choices += song.choices.size()
				s.points[j] += gain
				s.casts[j] += song.voices
				if song.full(): s.sweeps[j] += 1
				if gain >= 9: s.big+=1
				if song.voices<=3:
					s.few+=1
					if gain>=9: s.fewbig+=1
				if song.voices==2: s.duets += 1
				if song.called.size()==1:
					still+=1
					s.alone+=1
					if still>=4: s.sticky+=1
				else:
					still=0
				g.commit()
			var t: Dictionary = g.table
			var match_key := "+".join(formation)
			if not s.openings.has(match_key): s.openings[match_key]=[0,0,0]
			s.openings[match_key][t.winner]+=1
			for id in t.spot: s.biggest_lead[id]=s.biggest_lead.get(id,0)+1
			s.choices_per_show.append(invites)
			s.biggest.append_array(big_moment)
			for j in 2:
				var who: String = role[j]
				if not s.first_role.has(who): s.first_role[who] = [0,0,0]
				s.first_role[who][0]+=1
				s.first_role[who][1]+=int(t.winner==j)
				s.first_role[who][2]+=int(t.winner==2)
				activations[j].sort()
				var path := "+".join(activations[j])
				if path=="": s.no_play+=1
				s.both[path] = s.both.get(path,0)+1
			var shape := str(count)
			if not s.start_power.has(shape): s.start_power[shape] = [0,0,0]
			s.start_power[shape][t.winner]+=1
			var length := str(high_run.max())
			s.runs[length] = s.runs.get(length,0)+1
			if t.winner<2:
				var prev: Array = g.snapshots[t.turn-2].hearts
				if prev[t.winner]<prev[1-t.winner]: s.reversals+=1
				var earlier: Array = g.snapshots[maxi(0,t.turn-4)].hearts
				if absi(earlier[0]-earlier[1])>=20: s.locked[0]+=1
				if absi(prev[0]-prev[1])>=20: s.locked[1]+=1
				if absi(prev[0]-prev[1])>=25: s.locked_behind_25+=1
				var last: Array = g.snapshots[t.turn-1].hearts
				if last[1]<last[0] and t.winner==1: s.late_flips+=1
				s.pressure.append(absi(prev[0]-prev[1]))
				if earlier[t.winner]<earlier[1-t.winner]: s.flip+=1
				if absi(earlier[0]-earlier[1])>=10: s.down_10+=1
				if earlier[t.winner]+10<=earlier[1-t.winner]: s.wins_from_10+=1
			for side in 2:
				var id: String = loud[side]
				s.peaks[id] = s.peaks.get(id,0)+1
				if owned[side].is_empty(): s.drought+=1
				for key in owned[side]:
					if not s.builds.has(key): s.builds[key] = [0,0,0,0]
					var row: Array = s.builds[key]
					row[0]+=1
					row[1]+=int(t.winner==side)
					row[2]+=int(t.winner==2)
					row[3]+=owned[side][key]
			s.wins[2 if t.winner==2 else 0 if seat==t.winner else 1]+=1
			s.starts[t.winner]+=1
			s.gaps.append(absi(t.hearts[0]-t.hearts[1]))
			s.steps.append(t.turn)
			s.maxima.append(t.peak.max())
			s.complete.append(t.hearts.max())
			s.endpoints.append(t.hearts.min())
	for k in ["gaps","steps","maxima","complete","endpoints","biggest","choices_per_show","pressure"]:
		var a: Array = s[k]
		if a.is_empty(): continue
		a.sort()
		s[k]=[a[0],a[a.size()/10],a[a.size()/2],a[a.size()*9/10],a[-1],float(a.reduce(func(x,y):return x+y))/a.size()]
	return s

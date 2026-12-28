extends SceneTree

const Store = preload("res://content/json_store.gd")
const Catalog = preload("res://content/catalog.gd")
const Gateway = preload("res://net/gateway.gd")

const Show = preload("res://core/show.gd")
const Dealer = Show.Dealer

var db
var bots := []
var clients := []
var snapshots := [{}, {}]
var settings := {}
var deadline := 0
var checks := 0
var quit_now := false
var mismatch := false
var sent_invalid := false
var challenged := false
var came_back := false
var refused := ""
var key := ""
var highest := -1
var room := ""
var both_done := false
var held_check := false
var cache := ""
var rejected := 0
var validation := false
var tested_queue := false
var ack := false


func _init() -> void:
	Engine.max_fps = 100
	var args := OS.get_cmdline_user_args()
	settings = Store.read(args[0])
	cache = args[1]
	db = Catalog.new()
	db.folder = args[0].get_base_dir()
	check(not settings.is_empty(), "client config")
	deadline = Time.get_ticks_msec() + 90000
	bots = [Show.Strategy.new(db, "chill"), Show.Strategy.new(db, "chill")]
	for i in 2:
		clients.append(new_link(i))
	var old := Gateway.new(db, settings, "")
	old.build = "older"
	clients.append(old)


func check(ok: bool, problem: String) -> void:
	checks += 1
	if not ok:
		printerr("FAILED ", problem)
		quit_now = true


func new_link(i: int):
	var item := Gateway.new(db, settings, cache + str(i))
	item.stage.connect(update.bind(i))
	item.problem.connect(error.bind(i))
	return item


func error(code: String, i: int) -> void:
	if i == 0 and code == "deck":
		refused = code
		return
	check(false, "unexpected error " + code)


func update(p: Dictionary, i: int) -> void:
	var t: Dictionary = p.state
	check(not t.has("rng") and not t.has("lists") and not t.has("seed") and not t.has("serial"), "rng")
	check(t.decks[1].is_empty() and t.decks[0].size() == t.remaining[0], "deck")
	var d: Array = t.decks[0].duplicate()
	d.sort()
	check(d == t.decks[0], "order")
	check(t.hands[1].all(func(c): return c == null), "secret hand")
	if t.side != 0:
		check(t.offers.is_empty(), "secret offer")
	for f in p.frames:
		check(f.view.hands[1].all(func(c): return c == null), "frame hand")
		if f.kind == "draw" and f.side == 1:
			check(f.card == {}, "draw")
		if f.kind == "boost" and f.side == 1:
			check(f.targets == [], "boost")
	if p.cause == "":
		check(not p.has("replay") and not p.has("bands"), "private deck list")
	if p.rev == highest and sent_invalid and not challenged and not p.state.opening and p.state.side == 0:
		challenged = true
	if key != "" and i == 0:
		check(p.room == room and p.rev == highest, "resume exact state")
		check(p.state == snapshots[i].state, "resume same hand")
		came_back = true
		key = ""
	highest = maxi(p.rev, highest)
	snapshots[i] = p


func _process(_dt: float) -> bool:
	if quit_now or Time.get_ticks_msec() > deadline:
		printerr("LINK FAILED states=", clients.map(func(c): return c.state), " rev=", highest)
		quit(1)
		return false
	for c in clients:
		c.tick()
	if not mismatch:
		if clients[2].state == "version":
			mismatch = true
			clients.pop_back()
		return false
	var a = clients[0]
	var b = clients[1]
	if both_done:
		if a.state == "ready" and b.state == "ready":
			check(
				not FileAccess.file_exists(cache + "0") and not FileAccess.file_exists(cache + "1"), "session cleanup"
			)
			if quit_now:
				return false
			for c in clients:
				c.shutdown()
			print(
				"PASS network ",
				checks,
				" checks ",
				highest,
				" revisions, resume=",
				came_back,
				" version=",
				mismatch,
				" forged deck=",
				validation
			)
			quit(0)
		return false
	if a.state == "version" or b.state == "version":
		check(false, "rules do not match")
	if not validation and a.state == "ready":
		if refused == "":
			var bad = db.starter("late")
			bad.lead = "summer"
			a.queue(bad)
		else:
			validation = true
		return false
	if not validation:
		return false
	if a.state == "ready" and not ack:
		a.queue(db.starter("session"))
	if not tested_queue and a.state == "waiting":
		a.cancel()
		tested_queue = true
		return false
	if b.state == "ready" and tested_queue and a.state == "waiting":
		b.queue(db.starter("late"))
		ack = true
	if snapshots[0].is_empty() or snapshots[1].is_empty() or key != "":
		return false
	var x: Dictionary = snapshots[0]
	var y: Dictionary = snapshots[1]
	if x.rev != y.rev or a.pending or b.pending:
		return false
	check(x.key != y.key and x.room == y.room, "two seats")
	check(
		x.state.stage == y.state.stage and x.state.hearts == [y.state.hearts[1], y.state.hearts[0]], "identical board"
	)
	check(x.state.skills[0] == y.state.skills[1] and x.state.side == 1 - y.state.side, "seat mapping")
	if x.cause != "":
		check(x.cause == "score" and y.cause == "score", "score")
		check(x.state.winner == 1 - y.state.winner, "winner")
		check(x.replay == y.replay and Show.valid_header(db, x.replay), "final ticket")
		var g = Show.new(db, x.replay)
		check(g.restore(x.replay) and g.table.winner == (x.seat ^ x.state.winner), "deterministic replay")
		check(
			g.table.hearts[x.seat] == x.state.hearts[0] and g.table.hearts[y.seat] == y.state.hearts[0], "score replay"
		)
		for packet in [x, y]:
			var local: Dictionary = db.engine.LocalRecording(packet.replay, packet.seat)
			var review := Show.new(db, local)
			check(
				(
					review.restore(local)
					and review.table.hearts == packet.state.hearts
					and review.table.winner == packet.state.winner
				),
				"local replay"
			)
			check(
				(
					review.table.stage == packet.state.stage
					and review.table.hands[0] == packet.state.hands[0]
					and review.table.skills == packet.state.skills
				),
				"same concert on replay"
			)
		check(came_back and challenged and held_check and highest > 10, "played through")
		print("FINAL ", x.state.hearts)
		both_done = true
		a.leave()
		b.leave()
		return false
	if x.state.opening:
		if not x.held:
			a.act(["open", [0, 2]], x.rev)
		elif not y.held:
			held_check = true
			b.act(["open", [1]], y.rev)
		return false
	if not came_back and highest >= 6:
		key = x.key
		room = x.room
		a.shutdown()
		clients[0] = new_link(0)
		return false
	var side: int = x.state.side
	var turn: Dictionary = snapshots[side]
	if not sent_invalid:
		sent_invalid = true
		clients[side].act(["play", 100001, 0], turn.rev)
		return false
	if not challenged:
		return false
	var move: Array = preload("res://test/observer.gd").choose(bots[side], turn.state)
	check(clients[side].act(move, turn.rev), "act")
	check(not clients[side].act(move, turn.rev), "single request")
	return false

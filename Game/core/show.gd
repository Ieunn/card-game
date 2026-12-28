extends RefCounted

const Dealer = preload("res://core/dealer.gd")
const Resolve = preload("res://core/resolve.gd")
const Strategy = preload("res://core/strategy.gd")
var db
var header: Dictionary
var table: Dictionary
var history := []
var moves := []
var solver
var bots := []
var clips := []
var tracking := true


static func pairing(
	db, seed_value: int, band: Dictionary, level: String, preference: Variant, first: int, rival_lead := ""
) -> Dictionary:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value ^ 3482371
	var items: Array = db.rules.rivals[level].sets
	var rival: Dictionary
	if preference is Dictionary and db.valid_set(preference):
		rival = preference.duplicate(true)
	else:
		var pick: String = preference if db.sets.has(preference) else items[dice.randi_range(0, items.size() - 1)]
		rival = db.starter(pick)
	if db.rules.leads.has(rival_lead) and db.compatible(rival, rival_lead):
		rival.lead = rival_lead
	return {
		"signature": db.signature,
		"seed": seed_value,
		"bands": [band.duplicate(true), rival],
		"level": level,
		"first": first
	}


# UIDs, random draws and mulligans must keep the original physical deal order.
static func from_seat(recording: Dictionary, seat: int) -> Dictionary:
	var result := recording.duplicate(true)
	if seat == 0:
		return result
	result.first = 1 - result.first
	result.deal_first = 1 - result.get("deal_first", 0)
	result.bands.reverse()
	if result.has("hearts"):
		result.hearts.reverse()
	if result.get("winner", -1) >= 0:
		result.winner = 1 - result.winner
	if not result.moves.is_empty() and result.moves[0][0] == "open":
		var opening: Array = result.moves[0]
		result.moves[0] = ["open", opening[2], opening[1]]
	return result


static func valid_header(db, t: Variant) -> bool:
	if not t is Dictionary or t.get("signature") != db.signature:
		return false
	if not t.get("seed") is int or t.seed < 0 or t.seed > 4503599627370495 or t.get("first") not in [0, 1]:
		return false
	if t.get("deal_first", 0) not in [0, 1]:
		return false
	if not db.rules.rivals.has(t.get("level")) or not t.get("bands") is Array or t.bands.size() != 2:
		return false
	for band in t.bands:
		if not db.valid_set(band):
			return false
	return true


func _init(catalog, ticket: Dictionary, store_history := true, left := "", right := "") -> void:
	db = catalog
	header = {}
	for k in ["signature", "seed", "bands", "level", "first"]:
		header[k] = ticket[k]
	if ticket.get("deal_first", 0) != 0:
		header.deal_first = ticket.deal_first
	table = Dealer.fresh(db, header.seed, header.bands, header.first, header.get("deal_first", 0))
	solver = Resolve.new(db)
	tracking = store_history
	bots = [
		Strategy.new(db, left if left != "" else db.rules.autoplay),
		Strategy.new(db, right if right != "" else header.level)
	]


func ticket() -> Dictionary:
	var t := header.duplicate(true)
	t.moves = moves.duplicate(true)
	return t


func plan() -> Array:
	if table.opening:
		return ["open", bots[0].mulligan(table, 0), bots[1].mulligan(table, 1)]
	return bots[table.side].choose(table)


func act(move: Variant, animate := false) -> bool:
	if not Dealer.legal(db, table, move):
		return false
	if tracking:
		history.append(table.duplicate(true))
	moves.append(move.duplicate())
	solver.apply(table, move, animate)
	clips = solver.timeline
	return true


func restore(ticket_data: Dictionary, limit := -1) -> bool:
	if not valid_header(db, ticket_data) or not ticket_data.get("moves") is Array or ticket_data.moves.size() > 1024:
		return false
	if not moves.is_empty():
		return false
	var n: int = ticket_data.moves.size() if limit < 0 else limit
	if n > ticket_data.moves.size():
		return false
	for i in n:
		if not act(ticket_data.moves[i]):
			return false
	return true


func rewind(k: int) -> void:
	if k < 0 or k >= history.size():
		return
	table = history[k]
	history.resize(k)
	moves.resize(k)
	clips.clear()


func last_play(a: int = 0, whole_turn := false) -> int:
	var i := history.size() - 1
	while i > 0 and history[i].side != a:
		i -= 1
	if i <= 0:
		return -1
	if whole_turn:
		while i > 1 and history[i - 1].side == a:
			i -= 1
	return i


func best(who: int) -> Dictionary:
	var hit := {"start": 1, "end": 1, "n": -1, "id": "", "who": who}
	var start := 1
	var last := ""
	for i in range(1, moves.size()):
		var before: Dictionary = history[i]
		var after: Dictionary = table if i + 1 == history.size() else history[i + 1]
		if before.side == who:
			if moves[i][0] == "play" and moves[i][1] != 0:
				last = Dealer.card(before, moves[i][1]).id
			var points: int = after.hearts[who] - history[start].hearts[who]
			if points > hit.n:
				hit = {"start": start, "end": i + 1, "n": points, "id": last, "who": who}
		if moves[i][0] == "pass":
			start = i + 1
			last = ""
	hit.n = maxi(0, hit.n)
	return hit

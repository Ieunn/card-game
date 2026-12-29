extends RefCounted

const Dealer = preload("res://core/dealer.gd")
var db
var header: Dictionary
var table: Dictionary
var history := []
var clips := []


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
	return {"seed": seed_value, "bands": [band.duplicate(true), rival], "level": level, "first": first}


func _init(catalog, ticket: Dictionary) -> void:
	db = catalog
	header = ticket.get("header", ticket)
	table = ticket.table if ticket.has("table") else db.engine.DealCards(header.seed, header.bands, header.first)


func snapshot() -> Dictionary:
	return {"header": header, "table": table}


func plan() -> Array:
	if table.opening:
		return ["open", db.engine.Mulligan(table, 0), db.engine.Mulligan(table, 1)]
	return db.engine.Plan(table, db.rules.autoplay if table.side == 0 else header.level)


func act(move: Variant, animate := false) -> bool:
	var result: Dictionary = db.engine.Submit(table, move, animate)
	if result.is_empty():
		return false
	if table.side == 0 and not table.opening:
		var ended_turn: bool = move[0] == "pass" and not history.is_empty() and history.back().turn == table.turn
		if not ended_turn:
			history.append(table)
	table = result.table
	clips = result.frames
	return true


func undo() -> void:
	table = history.pop_back()
	clips.clear()

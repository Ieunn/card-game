extends RefCounted

var db
var level: String
var calls := 0
var mode := ""


func _init(catalog, difficulty: String) -> void:
	db = catalog
	level = difficulty


func mulligan(t: Dictionary, side: int) -> Array:
	return db.engine.Mulligan(t, side)


func choose(t: Dictionary) -> Array:
	# Preserve tie breaks in the original recorded practice games.
	var seed_value := hash([t.turn, t.stage, t.hearts, t.beats, t.hands[t.side], t.played, t.used]) + 109
	var variation := {}
	if not t.offers.is_empty() and t.offers[0].get("kind") == "talent":
		for id in t.offers[0].ids:
			variation[id] = float(hash([t.turn, t.hearts, id, t.stage]) % 100) / 60.0
	var result: Dictionary = db.engine.Plan(t, level, seed_value, variation, mode)
	calls += result.calls
	return result.move if result.move is Array else []

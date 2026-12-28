extends RefCounted


static func make(t: Dictionary, id: String, less: int = 0, bonus: int = 0) -> Dictionary:
	t.serial += 1
	return {"uid": t.serial, "id": id, "bonus": bonus, "less": less}


static func find(group: Array, uid: int) -> Dictionary:
	for c in group:
		if c.uid == uid:
			return c
	return {}


static func card(t: Dictionary, uid: int) -> Dictionary:
	var item := find(t.hands[t.side], uid)
	return find(t.stage, uid) if item.is_empty() else item


static func legal(db, t: Dictionary, move: Variant) -> bool:
	return db.engine.Legal(t, move)


static func choices(db, t: Dictionary) -> Array:
	return db.engine.Choices(t)


static func cost(db, t: Dictionary, c: Dictionary, owner := -1) -> int:
	return db.engine.Cost(t, c, owner)


static func value(db, c: Dictionary) -> int:
	return db.engine.Value(c)

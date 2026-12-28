extends RefCounted


# Placement and arrival order are independent. The slot is measured after
# the outgoing musician leaves, in the same coordinate system for both seats.
static func oldest(row: Array, except_uid := -1) -> Dictionary:
	var first: Dictionary = {}
	var oldest_at := 2147483647
	for c in row:
		if c.uid == except_uid:
			continue
		var at: int = c.get("entered", c.uid)
		if at < oldest_at:
			oldest_at = at
			first = c
	return first


static func before_entry(row: Array, capacity: int) -> Array:
	if row.size() < capacity:
		return row
	var rest := row.duplicate()
	rest.erase(oldest(row))
	return rest


static func place(t: Dictionary, c: Dictionary, slot := -1) -> void:
	t.arrivals += 1
	c.entered = t.arrivals
	c.less = 0
	t.stage.insert(t.stage.size() if slot < 0 else mini(slot, t.stage.size()), c)


static func targets(row: Array, c: Dictionary, key: String, target: int, dice: RandomNumberGenerator) -> Array:
	var at := row.find(c)
	var list := []
	match key:
		"pick", "duo":
			for j in row.size():
				if row[j].uid != target:
					continue
				list.append(row[j])
				if key == "duo" and j + 1 < row.size():
					list.append(row[j + 1])
				break
		"oldest":
			var first := oldest(row, c.uid)
			if not first.is_empty():
				list.append(first)
		"others", "all", "random_other":
			for b in row:
				if key == "all" or b.uid != c.uid:
					list.append(b)
			if key == "random_other" and not list.is_empty():
				return [list[dice.randi_range(0, list.size() - 1)]]
		"neighbors", "left", "right":
			if at > 0 and key != "right":
				list.append(row[at - 1])
			if at >= 0 and at + 1 < row.size() and key != "left":
				list.append(row[at + 1])
		"ends":
			if row.size() >= 2:
				list = [row.front(), row.back()]
	return list

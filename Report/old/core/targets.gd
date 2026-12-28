extends RefCounted

# Deterministic selectors are shared by the rule engine and the stage lights.
static func slots(who: String, seat: int, size: int) -> Array:
	var last := size - 1
	match who:
		"left": return [seat - 1] if seat > 0 else []
		"right": return [seat + 1] if seat < last else []
		"both": return slots("left", seat, size) + slots("right", seat, size)
		"far": return [last if seat * 2 <= last else 0]
		"all", "random", "pick": return range(size)
	return []


static func open(who: String, seat: int, size: int, called: Array) -> Array:
	var found := []
	for slot in slots(who, seat, size):
		if not called.has(slot):
			found.append(slot)
	return found


static func applies(condition: String, seat: int, size: int, margin: int) -> bool:
	match condition:
		"edge": return seat == 0 or seat == size - 1
		"middle": return seat > 0 and seat < size - 1
		"behind": return margin < 0
		"ahead": return margin > 0
		"tied": return margin == 0
	return true

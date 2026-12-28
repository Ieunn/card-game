extends RefCounted

const Resolve = preload("res://core/resolve.gd")


# Seat zero is always the local player. Moving seats does not mirror the
# shared row. Only the public fields of a frame pass through this function.
static func view(snapshot: Dictionary, seat: int) -> Dictionary:
	var out := {}
	for k in ["stage", "turn", "beats", "opening", "played", "used", "rebate", "reserved", "last", "past"]:
		out[k] = snapshot[k]
	for k in ["hearts", "leads", "looks", "skills", "rounds", "base", "remaining"]:
		out[k] = [snapshot[k][seat], snapshot[k][1 - seat]]
	out.side = snapshot.side ^ seat
	out.winner = snapshot.winner ^ seat if snapshot.winner >= 0 else -1
	var backs := []
	backs.resize(snapshot.hands[1 - seat].size())
	out.hands = [snapshot.hands[seat], backs]
	return out


static func table(t: Dictionary, seat: int) -> Dictionary:
	var out := view(Resolve.view(t), seat)
	out.offers = t.offers.duplicate(true) if seat == t.side else []
	var own: Array = t.decks[seat].duplicate()
	own.sort()
	out.decks = [own, []]
	return out


static func frames(events: Array, seat: int) -> Array:
	var clips := []
	for e in events:
		var f := {"kind": e.kind, "side": e.side ^ seat, "view": view(e.view, seat), "card": {}}
		if e.kind != "draw" or e.side == seat:
			f.card = e.card
		for field in ["n", "paid", "target", "base_score", "hit", "hold", "lucky", "steal", "pool"]:
			if e.has(field):
				f[field] = e[field]
		if e.has("targets"):
			f.targets = e.targets if e.side == seat else []
		clips.append(f)
	return clips

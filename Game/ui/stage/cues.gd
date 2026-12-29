extends RefCounted

const Formation = preload("res://ui/stage/formation.gd")
const Ink = preload("res://ui/shared/ink.gd")
var v
var cards


func _init(board) -> void:
	v = board
	cards = board.cards


func perform(e: Dictionary) -> float:
	var tempo: Dictionary = v.db.tempo
	var who: int = e.side
	var tint: Color = v.meter.colors[who]
	var id: String = e.card.get("id", "")
	var uid: int = e.card.get("uid", -2)
	var pos: Vector2 = v.where(uid)
	var before: Dictionary = v.state
	if e.has("view"):
		v.state = e.view
		if e.kind in ["change", "open"]:
			v.meter.reset(v.state)
		v.sync()
	var hold := .0
	match e.kind:
		"open", "reopen":
			v.app.sound.fx("deal", -1)
			hold = tempo.start
		"play", "spin":
			v.source = uid
			var is_record: bool = not v.db.cards[id].has("value")
			var seen: bool = v.gig.spectating() or who == 0
			if not seen:
				pos = Formation.BACKS.get_center()
			var target := Formation.RECORD if is_record or not seen else Vector2(800, 488)
			if e.kind == "spin":
				pos = Vector2(801, 385)
			hold = tempo.spin if e.kind == "spin" else tempo.present if not seen or is_record else tempo.play
			cards.show_play(e, pos, target, v.app.prefs.reduced, v.gig.get_speed())
			if e.target > 0:
				v.effects.note(target, v.where(e.target), tint, .12)
			v.app.sound.fx("slap", 0, 1.08 if e.kind == "spin" else 1.0)
			if is_record:
				v.app.sound.fx(v.db.cards[id].sound, -2)
				v.lights.hit(target.x, Color(v.db.cards[id].accent))
				v.effects.burst(target, Color(v.db.cards[id].accent))
		"swap":
			v.app.sound.fx("swipe", 0, 1.17)
			hold = tempo.swap
		"talent":
			v.hero_fx = .94
			v.app.sound.fx("claps", -3)
			v.effects.burst(v.where(0), Ink.GOLD)
			hold = tempo.skill + .25
		"skill":
			v.source = 0
			v.hero_fx = .68
			v.app.sound.fx(v.db.skills[id].sound)
			if e.target > 0:
				v.effects.note(v.where(0), v.where(e.target), tint)
			v.lights.hit(pos.x, tint)
			hold = tempo.skill if who == 0 else tempo.present
		"enter", "encore":
			if cards.temp_card and cards.temp_card.uid == uid:
				cards.clear_temp()
			var slot: int = v.state.stage.find(e.card)
			var dest := Formation.stage(maxi(0, slot), v.state.stage.size())
			var color := Color(v.db.cards[id].accent)
			if e.kind == "encore" and v.source >= 0 and uid != v.source:
				v.effects.note(v.where(v.source), dest, tint)
			v.app.sound.fx(v.db.cards[id].sound, 0, 1.0 if e.kind == "enter" else 1.09)
			v.effects.burst(dest + Vector2(20, -52), color)
			v.lights.hit(dest.x, color)
			v.focused = uid
			v.flick = 1
			hold = tempo.enter if e.kind == "enter" else tempo.encore
		"exit", "bounce":
			var to := pos + Vector2(0, -98)
			if e.kind == "bounce":
				to = Vector2(800, 710) if who == v.visible_side() else Formation.BACKS.get_center()
			cards.show_exit(e.card, before.stage.size(), pos, to, 0.0 if v.app.prefs.reduced else tempo.exit / v.gig.get_speed())
			v.app.sound.fx("flip", -4, .93)
			hold = tempo.exit
		"score":
			if uid != v.focused and cards.pieces.has(uid):
				v.focused = uid
				v.flick = 1
				v.lights.hit(pos.x, Color(v.db.cards[id].accent))
			var p: Vector2 = pos + Vector2(67 if pos.x < 1450 else -60, -79)
			p.y = clampf(p.y, 158, 700)
			v.effects.add_hearts(p, e.n, e.hearts, who, e.steal)
			if e.n >= 4:
				v.effects.burst(p, tint)
			hold = tempo.score if e.n >= 3 else tempo.score * .75
		"beat", "discount":
			if e.kind == "beat":
				v.beat_fx = 1.0
			v.effects.note(pos, Formation.BEATS if e.kind == "beat" else Vector2(785, 672), Ink.GOLD)
			v.app.sound.fx("beat", -2, 1.21)
			hold = tempo.beat + .08
		"boost":
			if not e.targets.is_empty():
				for item in e.targets:
					v.effects.note(pos, v.where(item) + Vector2(62, 34), Ink.PINK, .16)
			else:
				v.effects.note(pos, Formation.BACKS.get_center(), tint, .16)
			v.app.sound.fx("beat", -3, 1.08)
			hold = tempo.beat + .1
		"coin":
			var at := pos + Vector2(0, 10)
			at.y = clampf(at.y, 226, 700)
			var delta: float = v.effects.coin(at, e)
			hold = delta + .03 if e.get("hold", false) else tempo.heads
		"change":
			cards.clear_temp()
			v.app.sound.fx("beat", -2, 1.25 if who == 0 else .92)
			hold = tempo.change
		"draw":
			v.app.sound.fx("deal", -4, .96)
			hold = tempo.deal * .70
		"full":
			if who == v.visible_side():
				v.reject(0, v.db.say("fullhand"))
			hold = .22
	v.animate_cards()
	return hold

extends "res://ui/shared/ink.gd"

var desk


func _draw() -> void:
	var t: Dictionary = desk.state
	if desk.opening() or not desk.cards.offers.is_empty():
		_live(t)
		return
	var pointer = desk.pointer
	var showing: bool = desk.cards.temp_card != null
	var opponent: int = 1 - desk.visible_side()
	_hero(t)
	_beats(t)
	_live(t)
	var line: String = desk.gig.caption(t) if desk.gig.mode == "lesson" else ""
	if line != "" and desk.message_time == 0:
		_label(Vector2(800, 516), line)
	if pointer.held != -1 or pointer.selected != -1:
		var from: int = pointer.held if pointer.held != -1 else pointer.selected
		if not pointer.choices.has(0):
			_link(from, pointer)
	if desk.message_time > 0:
		var c: Vector2 = desk.message_pos
		var w := maxf(151, BODY.get_string_size(desk.message, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x + 36)
		var r := Rect2(c - Vector2(w * .5, 24), Vector2(w, 48))
		brush(r.grow(4), BLACK, "tear")
		line_text(desk.message, r, 22, GOLD, BODY)
	if pointer.dwell >= db.tempo.peek and not pointer.dragging and not showing:
		match pointer.area:
			"hero0", "hero1", "skill":
				var a: int = desk.visible_side() if pointer.area == "skill" else int(pointer.area.right(1))
				_tip(t.leads[a], a, pointer.area == "skill")
			"enemy":
				_label(Vector2(1467, 260), db.say("remaining", {"n": t.remaining[opponent]}))


func _link(from: int, pointer) -> void:
	var start: Vector2 = desk.where(from)
	var goal: Vector2 = pointer.pos
	if pointer.choices.has(pointer.hot):
		goal = desk.where(pointer.hot)
	for uid in pointer.choices:
		if not desk.cards.pieces.has(uid):
			continue
		var c = desk.cards.pieces[uid]
		var tint := GOLD if pointer.hot == uid else MINT
		var edge: Vector2 = c.size * c.scale * .5
		for k in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var point: Vector2 = c.center() + (edge + Vector2.ONE * 4) * k
			draw_polyline(
				PackedVector2Array([point - Vector2(k.x * 21, 0), point, point - Vector2(0, k.y * 23)]), tint, 5.0, true
			)
	var arc := start.lerp(goal, .5) - Vector2(0, 88)
	for j in range(2, 22):
		var x := j / 22.0
		draw_circle(start.lerp(arc, x).lerp(arc.lerp(goal, x), x), 4, GOLD, true, -1, true)
	draw_circle(goal, 21, DARK, true, -1, true)
	pict("mic", goal, 15, GOLD)


func _beats(t: Dictionary) -> void:
	var active: bool = desk.playable()
	var tone := GOLD if active or desk.gig.spectating() else MINT
	var center: Vector2 = desk.Formation.BEATS
	if t.side == 1 and not desk.gig.spectating():
		var r: Rect2 = desk.Formation.ACTION.grow_individual(5, -10, 5, -10)
		brush(r.grow(10), BLACK, "swipe")
		line_text(db.say("their_turn"), r, 31, MINT)
	var amount: int = t.beats
	brush(Rect2(center - Vector2(122, 60), Vector2(244, 122)), BLACK, "swipe")
	if desk.beat_fx > 0 and not desk.app.prefs.reduced:
		impact(center - Vector2(27, 12), Vector2(67, 61) * sin(desk.beat_fx * PI), GOLD, 9)
	beat_badge(center - Vector2(27, 12), amount, tone if amount > 0 else FAINT, 30)
	line_text(db.say("beat.one" if amount == 1 else "beat"), Rect2(center.x + 11, center.y - 39, 67, 55), 30, PAPER)
	var slots: int = maxi(amount, t.allowance)
	var step: float = 154.0 / maxi(1, slots)
	for i in slots:
		slash(
			Rect2(center.x - 77 + i * step, center.y + 29, step - 2, 10),
			tone if i < amount else Color("#50365d"),
			minf(3, step * .22)
		)


func _hero(t: Dictionary) -> void:
	var a: int = desk.visible_side()
	var id: String = t.skills[a]
	var hero: Dictionary = db.skills[id]
	var can: bool = desk.playable() and not t.hints[0].targets.is_empty()
	var fill := GOLD if can or desk.gig.spectating() else FAINT
	var hot: bool = desk.pointer.area == "skill" or desk.pointer.selected == 0 or desk.pointer.held == 0
	var c: Vector2 = desk.Formation.SKILL.get_center()
	var r := 69.0 if hot else 63.0
	if desk.hero_fx > 0 and a == t.side and not desk.app.prefs.reduced:
		r += 8 * sin(desk.hero_fx * 4.6)
	disc(c, r + 20, desk.time * 1.5, fill)
	portrait(db.portrait_of(t.leads[a], t.looks[a]), c, r, GOLD if hot or t.skills[a] != t.leads[a] else PAPER)
	beat_badge(c + Vector2(-53, -44), hero.cost, fill, 23)
	var plate := Rect2(c.x - 80, c.y + 41, 160, 49)
	brush(plate.grow(7), BLACK, "paint")
	brush(plate.grow(2), GOLD if hot else PAPER, "paint")
	line_text(db.say("skill." + id), plate, 30, DARK)
	if t.used and t.side == a:
		draw_circle(c, r + 5, Color("#231127ad"), true, -1, true)
		pict("check", c, 22, PAPER)
	if desk.hero_fx > 0 and t.side != a:
		_tip(t.leads[t.side], t.side, false)


func _tip(lead: String, who: int, skill: bool) -> void:
	var id: String = desk.state.skills[who]
	var w := 315.0
	var p := Vector2(24 if who == 0 or skill else 1261, 214 if skill else 145)
	var r := Rect2(p, Vector2(w, 134))
	pasted(Rect2(p + Vector2(1, 6), r.size), BLACK)
	pasted(r, PAPER)
	beat_badge(p + Vector2(34, 31), db.skills[id].cost, GOLD, 19)
	line_text(db.say(lead), Rect2(p + Vector2(68, 5), Vector2(83, 51)), 29, DARK)
	slash(Rect2(p + Vector2(160, 12), Vector2(133, 37)), DARK, 9)
	line_text(db.say("skill." + id), Rect2(p + Vector2(169, 12), Vector2(114, 37)), 24, GOLD)
	paragraph(db.line(id), Rect2(p + Vector2(16, 58), Vector2(w - 32, 61)), 22, DARK, 2)


func _live(t: Dictionary) -> void:
	if desk.gig.mode != "online":
		return
	var link = desk.app.link
	var now := Time.get_ticks_msec()
	if link.State == "returning":
		_label(Vector2(800, 715 if desk.opening() else 515), db.say("net.returning"))
	elif desk.opening() and desk.gig.session.Held:
		_label(Vector2(800, 753), db.say("opening.wait"))
	elif link.AwayUntil > now:
		_label(Vector2(800, 222 if desk.opening() else 516), db.say("net.away"))
	if link.State == "playing" and (desk.opening() or t.side == 0):
		var left := maxi(0, ceili((link.TurnEnd - now) / 1000.0))
		if left <= db.tempo.warning_seconds:
			var c := Vector2(1460, 717 if desk.opening() else 601)
			draw_circle(c, 31, DARK, true, -1, true)
			draw_arc(c, 28, -PI * .5, -PI * .5 + TAU * left / db.tempo.warning_seconds, 36, GOLD, 5, true)
			line_text(str(left), Rect2(c - Vector2(27, 23), Vector2(54, 46)), 29, PAPER, NUM)


func _label(c: Vector2, text: String) -> void:
	var w := maxf(126, BODY.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x + 34)
	var r := Rect2(c.x - w * .5, c.y - 21, w, 42)
	brush(r.grow(6), BLACK, "tear")
	line_text(text, r, 23, PAPER, BODY)

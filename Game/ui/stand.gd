extends "res://ui/ink.gd"

var desk
var db


func setup(board) -> void:
	desk = board
	db = desk.db
	size = FULL.size
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _draw() -> void:
	var t: Dictionary = desk.state
	if t.is_empty():
		return
	var pointer = desk.pointer
	if desk.opening():
		_opening(t)
		_live(t)
		return
	if not desk.offers.is_empty():
		draw_rect(FULL, Color("#10091bdc"))
		banner(db.say("talent" if desk.reveal else "choose"), 150, 392)
		_live(t)
		return
	var showing: bool = desk.temp_card != null
	var opponent: int = 1 - desk.visible_side()
	_hand_stack(t.hands[opponent].size(), opponent)
	if t.last != "" and not showing and not desk.peek_card:
		_last(t.last)
	_hero(t)
	_beats(t)
	if not desk.gig.spectating():
		_pile(t)
	_live(t)
	var line: String = desk.gig.caption(t) if desk.gig.mode == "lesson" else ""
	if line != "" and desk.message_time == 0:
		_label(Vector2(800, 516), line)
	elif desk.banner_time > 0:
		var w := maxf(222, FACE.get_string_size(desk.banner, HORIZONTAL_ALIGNMENT_LEFT, -1, 29).x + 77)
		var r := Rect2(800 - w / 2, 493, w, 48)
		slash(r, DARK, 12, 2, desk.meter.colors[t.side])
		line_text(desk.banner, r, 28, PAPER)
	if pointer.held != -1 or pointer.selected != -1:
		var from: int = pointer.held if pointer.held != -1 else pointer.selected
		if not pointer.choices.has(0):
			_link(from, pointer)
	if desk.message_time > 0:
		var c: Vector2 = desk.message_pos
		var w := maxf(151, bold().get_string_size(desk.message, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x + 36)
		var r := Rect2(c - Vector2(w * .5, 24), Vector2(w, 48))
		round_box(r, DARK, 22, 2, GOLD)
		line_text(desk.message, r, 22, GOLD, bold())
	if pointer.dwell >= db.tempo.peek and not pointer.dragging and not showing:
		match pointer.area:
			"hero0", "hero1", "skill":
				var a: int = desk.visible_side() if pointer.area == "skill" else int(pointer.area.right(1))
				_tip(t.leads[a], a, pointer.area == "skill")
			"enemy":
				_label(Vector2(1467, 260), db.say("remaining", {"n": t.remaining[opponent]}))
			"pile":
				_label(Vector2(1506, 734), db.say("deck"))
		if pointer.hot > 0 and desk.playable() and desk.pieces.has(pointer.hot) and pointer.selected == -1:
			var c = desk.pieces[pointer.hot]
			if c.zone == "stage" and desk.banner_time <= 0:
				_label(Vector2(c.center().x, 507), db.say("replay"))


func _link(from: int, pointer) -> void:
	var start: Vector2 = desk.where(from)
	var goal: Vector2 = pointer.pos
	if pointer.choices.has(pointer.hot):
		goal = desk.where(pointer.hot)
	for uid in pointer.choices:
		if not desk.pieces.has(uid):
			continue
		var c = desk.pieces[uid]
		var r = Rect2(c.center() - c.size * c.scale * .5, c.size * c.scale)
		round_box(r.grow(3), Color.TRANSPARENT, 18, 3, GOLD if pointer.hot == uid else MINT)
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
		round_box(r, Color("#160d29ec"), 27, 2, MINT)
		line_text(db.say("their_turn"), r, 31, MINT)
	var amount: int = t.beats
	round_box(Rect2(center - Vector2(96, 53), Vector2(192, 106)), Color("#1c0e2bed"), 21, 3, Color("#683e64"))
	beat_badge(center - Vector2(27, 12), amount, tone if amount > 0 else FAINT, 30)
	line_text(db.say("beat.one" if amount == 1 else "beat"), Rect2(center.x + 11, center.y - 39, 67, 55), 30, PAPER)
	var slots: int = maxi(amount, desk.Dealer.allowance(db, t, t.side))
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
	var can: bool = (
		desk.playable()
		and t.beats >= hero.cost
		and not t.used
		and not desk.Dealer.options(t, desk.Dealer.need(db, t, 0)).is_empty()
	)
	var fill := GOLD if can or desk.gig.spectating() else FAINT
	var hot: bool = desk.pointer.area == "skill" or desk.pointer.selected == 0 or desk.pointer.held == 0
	var c: Vector2 = desk.skill_box.get_center()
	var r := 69.0 if hot else 63.0
	if desk.hero_fx > 0 and a == t.side:
		r += 8 * sin(desk.hero_fx * 4.6)
	disc(c, r + 20, desk.time * 1.5, fill)
	portrait(db.portrait_of(t.leads[a], t.looks[a]), c, r, GOLD if hot or t.skills[a] != t.leads[a] else PAPER)
	beat_badge(c + Vector2(-53, -44), hero.cost, fill, 23)
	var plate := Rect2(c.x - 79, c.y + 41, 158, 48)
	slash(plate, GOLD if hot else PAPER, 12, 4, DARK)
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
	round_box(Rect2(p + Vector2(1, 6), r.size), BLACK, 17)
	round_box(r, PAPER, 17, 4, DARK)
	beat_badge(p + Vector2(34, 31), db.skills[id].cost, GOLD, 19)
	line_text(db.say(lead), Rect2(p + Vector2(68, 5), Vector2(83, 51)), 29, DARK)
	slash(Rect2(p + Vector2(160, 12), Vector2(133, 37)), DARK, 9)
	line_text(db.say("skill." + id), Rect2(p + Vector2(169, 12), Vector2(114, 37)), 24, GOLD)
	paragraph(db.line(id), Rect2(p + Vector2(16, 58), Vector2(w - 32, 61)), 22, DARK, 2)


func _hand_stack(count: int, who: int) -> void:
	if count < 1:
		return
	for i in count:
		var offset := i - (count - 1) * .5
		var c: Vector2 = desk.Formation.stack(i, count)
		draw_set_transform(c, deg_to_rad(6.6 * offset), Vector2(.85, .85))
		var tag: String = desk.state.looks[who].get("sleeve", "")
		if db.shop.packs.has(tag) and db.shop.packs[tag].type == "sleeve":
			sleeve_back(db.shop.packs[tag], Vector2.ZERO, 1)
			continue
		round_box(Rect2(-39, -52, 78, 104), DARK, 8, 3, BLACK)
		round_box(Rect2(-36, -49, 72, 98), Color("#4f285e"), 6, 3, desk.meter.colors[who])
		disc(Vector2.ZERO, 28, 0.9, desk.meter.colors[who])
	draw_set_transform(Vector2.ZERO)
	var rect := Rect2(1443, 252, 50, 38)
	round_box(rect, DARK, 17, 2, desk.meter.colors[who])
	line_text(str(count), rect, 29, PAPER, NUM)


func _last(id: String) -> void:
	var c: Vector2 = desk.last_box.get_center()
	draw_set_transform(c, -.09)
	disc(Vector2(24, 0), 60, desk.time, MINT)
	round_box(Rect2(-78, -60, 119, 119), DARK, 7, 4, MINT)
	draw_texture_rect(art(db.cards[id].art), Rect2(-74, -56, 111, 111), false)
	slash(Rect2(-76, 37, 155, 38), DARK, 9)
	line_text(db.name_of(id), Rect2(-65, 37, 134, 38), 23, MINT)
	draw_set_transform(Vector2.ZERO)


func _pile(t: Dictionary) -> void:
	var n: int = t.remaining[0]
	draw_set_transform(
		desk.pile_box.get_center() - Vector2(10, 0),
		-.12 if desk.pointer.area == "pile" else -.08,
		Vector2.ONE * (.94 if desk.pointer.area == "pile" else .86)
	)
	for i in 3:
		round_box(
			Rect2(-42 + i * 4, -28 - i * 4, 57, 73), Color("#55294c") if i < 2 else DARK, 7, 2, FAINT if i < 2 else PINK
		)
	var tag: String = t.looks[0].get("sleeve", "")
	if db.shop.packs.has(tag) and db.shop.packs[tag].type == "sleeve":
		sleeve_back(db.shop.packs[tag], Vector2(-5, 1), .74)
	else:
		disc(Vector2(-5, 1), 22, .2, PINK)
	line_text(str(n), Rect2(23, -33, 54, 66), 38, PAPER, NUM, HORIZONTAL_ALIGNMENT_CENTER, 5)
	draw_set_transform(Vector2.ZERO)


func _live(t: Dictionary) -> void:
	if desk.gig.mode != "online":
		return
	var link = desk.gig.link
	var now := Time.get_ticks_msec()
	if link.state == "returning":
		_label(Vector2(800, 715 if desk.opening() else 515), db.say("net.returning"))
	elif desk.opening() and desk.gig.held:
		_label(Vector2(800, 753), db.say("opening.wait"))
	elif link.away_until > now:
		_label(Vector2(800, 222 if desk.opening() else 516), db.say("net.away"))
	if link.state == "playing" and (desk.opening() or t.side == 0):
		var left := maxi(0, ceili((link.turn_end - now) / 1000.0))
		if left <= 18:
			var c := Vector2(1460, 717 if desk.opening() else 601)
			draw_circle(c, 31, DARK, true, -1, true)
			draw_arc(c, 28, -PI * .5, -PI * .5 + TAU * left / 18.0, 36, GOLD, 5, true)
			line_text(str(left), Rect2(c - Vector2(27, 23), Vector2(54, 46)), 29, PAPER, NUM)


func _label(c: Vector2, text: String) -> void:
	var w := maxf(126, bold().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x + 34)
	var r := Rect2(c.x - w * .5, c.y - 21, w, 42)
	round_box(r, DARK, 21, 2, PAPER)
	line_text(text, r, 23, PAPER, bold())


func banner(caption: String, y: float, w: float) -> void:
	draw_set_transform(Vector2(800, y), -.033)
	slash(Rect2(-w / 2, -36, w, 86), DARK, 17)
	slash(Rect2(-w / 2, -44, w, 85), PINK, 17, 4, DARK)
	line_text(caption, Rect2(-w * .5 + 20, -45, w - 40, 85), 53, PAPER, FACE, HORIZONTAL_ALIGNMENT_CENTER, 5)
	draw_set_transform(Vector2.ZERO)


func _opening(t: Dictionary) -> void:
	draw_rect(FULL, Color("#110821b4"))
	banner(db.say("deal"), 131, 338)
	for a in 2:
		var id: String = t.leads[a]
		var lead: Dictionary = db.rules.leads[id]
		var x := 319 if a == 0 else 1281
		portrait(db.portrait_of(id, t.looks[a]), Vector2(x, 120), 63, desk.meter.colors[a])
		var label := Rect2(x - 85, 167, 170, 47)
		slash(label, DARK, 14, 3, desk.meter.colors[a])
		line_text(db.say(id), label, 32, PAPER)
		line_text(
			db.say("opening" if a == t.side else "second"),
			Rect2(x - 75, 213, 150, 44),
			23,
			GOLD if a == t.side else FAINT,
			bold()
		)

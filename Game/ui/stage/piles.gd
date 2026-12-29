extends "res://ui/shared/ink.gd"

var desk
var hovered := false:
	set(value):
		if hovered != value:
			hovered = value
			queue_redraw()


func _draw() -> void:
	var t: Dictionary = desk.state
	if desk.opening():
		_opening(t)
	elif not desk.cards.offers.is_empty():
		draw_rect(FULL, Color("#10091bdc"))
		banner(db.say("talent" if desk.cards.reveal else "choose"), 150, 392)
	else:
		_hand_stack(t.other_count, 1 - desk.visible_side())
		if not desk.gig.spectating():
			_pile(t)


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


func _pile(t: Dictionary) -> void:
	var n: int = t.remaining[0]
	draw_set_transform(
		desk.Formation.DRAW.get_center() - Vector2(10, 0),
		-.12 if hovered else -.08,
		Vector2.ONE * (.94 if hovered else .86)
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


func banner(caption: String, y: float, w: float) -> void:
	draw_set_transform(Vector2(800, y), -.033)
	brush(Rect2(-w / 2 - 23, -41, w + 46, 110), BLACK, "swipe")
	brush(Rect2(-w / 2 - 24, -51, w + 48, 109), PINK, "streak")
	line_text(caption, Rect2(-w * .5 + 20, -45, w - 40, 85), 53, PAPER, FACE, HORIZONTAL_ALIGNMENT_CENTER, 5)
	draw_set_transform(Vector2.ZERO)


func _opening(t: Dictionary) -> void:
	draw_rect(FULL, Color("#110821b4"))
	banner(db.say("deal"), 131, 338)
	for a in 2:
		var id: String = t.leads[a]
		var x := 319 if a == 0 else 1281
		portrait(db.portrait_of(id, t.looks[a]), Vector2(x, 120), 63, desk.meter.colors[a])
		var label := Rect2(x - 85, 167, 170, 47)
		brush(label.grow(7), desk.meter.colors[a], "streak")
		brush(label.grow(2), BLACK, "paint")
		line_text(db.say(id), label, 32, PAPER)
		line_text(
			db.say("opening" if a == t.side else "second"),
			Rect2(x - 75, 213, 150, 44),
			23,
			GOLD if a == t.side else FAINT,
			BODY
		)

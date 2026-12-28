extends "res://ui/panel.gd"

var wardrobe
var page := 0
var time := 0.0


func build() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	wardrobe = app.profile.wardrobe
	circle("back", Vector2(63, 62), "back", "back", 58)
	refresh()


func refresh() -> void:
	for id in actions.keys():
		if id == "back":
			continue
		var old = actions[id]
		remove_child(old)
		old.queue_free()
		actions.erase(id)
	var all: Array = wardrobe.catalog.keys()
	if all.size() > 3:
		circle("prev", Vector2(616, 839), "left", "prev", 54)
		circle("next", Vector2(984, 839), "right", "next", 54)
	for i in range(3 * page, mini(all.size(), 3 * page + 3)):
		var id: String = all[i]
		var pack: Dictionary = wardrobe.catalog[id]
		var equipped: bool = wardrobe.worn.get(pack.type) == id
		var owned: bool = wardrobe.owned.has(id)
		var title: String = db.say("wear.default" if equipped else "wear" if owned else "redeem", {"n": pack.price})
		var button = btn(
			"pack:" + id,
			Rect2(_x(i) - 149, 666, 298, 66),
			title,
			"parade",
			MINT if equipped else GOLD,
			"check" if equipped else "",
			30,
			-1
		)
		button.locked = not owned and wardrobe.tickets < pack.price


func _x(i: int) -> float:
	return 800.0 + (i % 3 - (mini(3, wardrobe.catalog.size() - page * 3) - 1) * .5) * 470


func _activate(key: String) -> void:
	if key == "back":
		app.home()
		return
	if key in ["prev", "next"]:
		page = posmod(page + (1 if key == "next" else -1), ceili(wardrobe.catalog.size() / 3.0))
	elif wardrobe.select(key.get_slice(":", 1)):
		app.profile.save()
		app.sound.fx("claps", -6)
	refresh()


func _process(delta: float) -> void:
	if not app.profile.reduced:
		time += delta
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(art("stage"), FULL, false)
	draw_rect(FULL, Color("#150725c5"))
	line_text(db.say("store"), Rect2(124, 18, 433, 90), 55, PAPER, FACE, HORIZONTAL_ALIGNMENT_LEFT)
	slash(Rect2(1304, 39, 225, 65), GOLD, 15, 3, BLACK)
	line_text(db.say("wallet", {"n": wardrobe.tickets}), Rect2(1329, 40, 171, 60), 31, DARK)
	var all: Array = wardrobe.catalog.keys()
	for i in range(3 * page, mini(all.size(), 3 * page + 3)):
		var id: String = all[i]
		var pack: Dictionary = wardrobe.catalog[id]
		var x := _x(i)
		var tone := Color(pack.accent)
		var area := Rect2(x - 202, 143, 404, 642)
		round_box(area, BLACK, 21, 4, tone)
		var center := Vector2(x, 368)
		disc(center, 175, time * .91, tone)
		draw_set_transform(center, -.04 + sin(time * 1.9 + i) * .016)
		var slot := Rect2(-146, -146, 292, 292)
		if pack.type == "outfit":
			round_box(slot.grow(5), PAPER, 8)
			for j in db.rules.leads.size():
				var lead: String = db.rules.leads.keys()[j]
				var dx: int = 146 * (j % 2)
				var dy := 146 * floori(j / 2.0)
				draw_texture_rect(art(pack.art[lead]), Rect2(-146 + dx, -146 + dy, 146, 146), false)
		else:
			for j in range(-1, 2):
				draw_set_transform(center + Vector2(j * 53, absi(j) * 9), j * .23)
				sleeve_back(pack, Vector2.ZERO, 2.12)
		draw_set_transform(Vector2.ZERO)
		line_text(db.say("pack." + id), Rect2(x - 182, 537, 364, 62), 43, PAPER)
		line_text(db.say("pack." + pack.type), Rect2(x - 166, 601, 332, 42), 24, tone, bold())

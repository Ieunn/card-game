extends "res://ui/shared/panel.gd"

const PER_PAGE := 8
var album_page := 0
var sheet_count := 0


func wall() -> void:
	draw_texture_rect(art("backstage"), FULL, false)
	draw_rect(FULL, Color("#0c081b45"))


func setlist(tint: Color, ruled := true) -> void:
	var x := 1103.0
	polygon([x + 7, 21, 1583, 2, 1568, 846, 1541, 885, 1111, 869], BLACK, 4)
	polygon([x + 13, 23, 1574, 9, 1563, 860, 1547, 879, 1109, 866], PAPER, 2)
	polygon([x + 19, 31, 1569, 14, 1557, 859, 1539, 870, 1116, 861], Color("#1b142a"), 2)
	if ruled:
		brush(Rect2(1131, 92, 402, 12), tint, "swipe")
	for i in 2:
		var pos := Vector2(1167 + 303 * i, 22)
		draw_set_transform(pos, -.12 + .19 * i)
		brush(Rect2(-53, -13, 106, 26), Color(tint, .88), "tear")
	draw_set_transform(Vector2.ZERO)
	for i in 9:
		var y := 116 + 81 * i
		draw_circle(Vector2(1119, y), 4.2, BLACK, true, -1, true)
		draw_line(Vector2(1099, y + 1), Vector2(1119, y), FAINT, 3.7, true)


func _invisible(key: String, r: Rect2, label: String):
	var b = btn(key, r, "", "label", DARK)
	b.accessibility_name = label
	b.entered.connect(queue_redraw)
	b.mouse_exited.connect(queue_redraw)
	return b


func this_page() -> int:
	return mini(PER_PAGE, sheet_count - album_page * PER_PAGE)


func album_scale() -> float:
	return .765 if this_page() > 6 else 1.0


func album_center(i: int) -> Vector2:
	var count := this_page()
	var columns := 4 if count > 6 else 3
	var row := floori(float(i) / columns)
	var across := mini(columns, count - row * columns)
	var factor := album_scale()
	return Vector2(
		562 + ((i % columns) - (across - 1) * .5) * 347 * factor,
		443 if count <= columns else 442 + (row - .5) * (319 if columns == 3 else 288)
	)


func draw_album(b: Dictionary, index: int, chosen: int, clock: float) -> void:
	var cover: String = b.get("cover", b.cards[0])
	var tone := Color(db.cards[cover].accent)
	var pos := album_center(index % PER_PAGE)
	var over: bool = actions["album:" + str(index)].over
	var angle := deg_to_rad([-2.6, 1.8, -2, 1.5, -1.8, 1.3][index % 6])
	var selected := index == chosen
	var edge := GOLD if selected else MINT if over else PAPER
	draw_set_transform(pos - Vector2(0, 7 if over else 0), angle, Vector2.ONE * album_scale())
	disc(Vector2(45, 1), 116, clock * (1.25 if selected else .31), tone)
	var jacket := Rect2(-146, -126, 246, 246)
	pasted(Rect2(jacket.position + Vector2(4, 10), jacket.size), BLACK, BLACK, 8)
	pasted(jacket.grow(5 if selected else 2), edge, BLACK, 9)
	draw_texture_rect(art(db.cards[cover].art), jacket.grow(-5), false)
	brush(Rect2(-166, 60, 318, 85), edge, "swipe")
	brush(Rect2(-168, 55, 319, 84), BLACK, "paint")
	line_text(db.title(b), Rect2(-88, 64, 183, 65), 38, edge)
	portrait(db.portrait_of(b.lead, app.player.Wardrobe.worn), Vector2(-127, 90), 34, edge)
	seal(db, db.rules.leads[b.lead].genre, Vector2(-120, -99), 23)
	if selected:
		draw_circle(Vector2(99, -114), 24, DARK, true, -1, true)
		draw_circle(Vector2(99, -114), 20, GOLD, true, -1, true)
		pict("check", Vector2(99, -114), 16, DARK)
	draw_set_transform(Vector2.ZERO)


func bind_albums(collection: Array) -> void:
	sheet_count = collection.size()
	album_page = clampi(album_page, 0, maxi(0, ceili(float(sheet_count) / PER_PAGE) - 1))
	for i in range(PER_PAGE * album_page, PER_PAGE * album_page + this_page()):
		var c := album_center(i % PER_PAGE)
		var box := Vector2(321, 285) * album_scale()
		_invisible("album:" + str(i), Rect2(c - box * .5, box), db.title(collection[i]))
	if sheet_count > PER_PAGE:
		circle("older", Vector2(410, 822), "left", "prev", 51)
		circle("newer", Vector2(706, 822), "right", "next", 51)


func draw_albums(collection: Array, chosen: int, clock: float) -> void:
	for i in range(PER_PAGE * album_page, PER_PAGE * album_page + this_page()):
		draw_album(collection[i], i, chosen, clock)
	if sheet_count > PER_PAGE:
		line_text(
			str(album_page + 1) + " / " + str(ceili(float(sheet_count) / PER_PAGE)),
			Rect2(447, 787, 220, 69),
			37,
			PAPER,
			NUM
		)

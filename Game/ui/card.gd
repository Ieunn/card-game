extends "res://ui/ink.gd"

const W := 246.0
const H := 326.0
const COPY := Rect2(11, 237, W - 22, 71)
var key := ""
var uid := -1
var zone := ""
var db
var accent := GOLD
var ready_now := true
var highlighted := false
var mark := false
var switching := false
var cost := 0
var points := 0
var qty := 0
var text := ""
var typeset := {}
var title := ""
var poster: Texture2D
var base_price := 0
var record := false
var talent := false
var genre := ""


func setup(catalog, id: String, where: String, width: float = 246.0) -> void:
	db = catalog
	zone = where
	key = id
	talent = db.rules.talents.has(id)
	var data: Dictionary = db.skills[id] if talent else db.cards[id]
	base_price = data.cost
	points = data.get("value", 0)
	cost = base_price
	genre = data.get("genre", "")
	accent = GOLD if talent else Color(data.accent)
	record = not data.has("value") and not talent
	poster = art(db.cards[data.art].art if talent else data.art)
	size = Vector2(W, H)
	pivot_offset = size * .5
	scale = Vector2.ONE * width / W
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	localize()


static func copy_layout(words: String, locale: String) -> Dictionary:
	var chinese := locale == "zh_CN"
	return compose(words, COPY.size, 24 if chinese else 22, 2 if chinese else 3, 1)


func localize() -> void:
	title = db.name_of(key)
	text = db.line(key)
	typeset = copy_layout(text, db.locale)
	accessibility_name = title + "  " + text
	queue_redraw()


func place(c: Vector2, angle := 0.0) -> void:
	position = c - pivot_offset
	rotation_degrees = angle


func center() -> Vector2:
	return position + pivot_offset


func contains(p: Vector2) -> bool:
	return visible and Rect2(Vector2.ZERO, size).has_point(get_transform().affine_inverse() * p)


func status(price: int, value: int, available: bool, active: bool) -> void:
	if ready_now != available or highlighted != active or cost != price or points != value:
		cost = price
		points = value
		ready_now = available
		highlighted = active
		queue_redraw()


const TICKET := [
	Vector2(5, 23),
	Vector2(22, 4),
	Vector2(211, 0),
	Vector2(242, 22),
	Vector2(246, 181),
	Vector2(238, 190),
	Vector2(244, 202),
	Vector2(242, 309),
	Vector2(228, 323),
	Vector2(13, 326),
	Vector2(2, 315),
	Vector2(0, 219),
	Vector2(9, 205),
	Vector2(1, 193)
]
const SLEEVE := [
	Vector2(1, 188),
	Vector2(58, 169),
	Vector2(196, 167),
	Vector2(246, 180),
	Vector2(242, 311),
	Vector2(229, 324),
	Vector2(7, 326),
	Vector2(0, 309)
]


func _draw() -> void:
	var edge := GOLD if talent else genre_color(db, genre)
	var silhouette := PackedVector2Array(SLEEVE if record else TICKET)
	var rim := silhouette.duplicate()
	rim.append(silhouette[0])
	if highlighted:
		draw_polyline(rim, GOLD, 17, true)
	draw_polyline(rim, BLACK, 8, true)
	draw_colored_polygon(silhouette, edge)
	if record:
		_record(edge)
	else:
		_portrait(edge)
	brush(Rect2(2, 201, W - 4, 122), PAPER, "tear")
	draw_rect(Rect2(8, 217, W - 16, 96), PAPER)
	_nameplate(edge)
	if not talent:
		seal(db, genre, Vector2(220, 23), 23, zone == "view" or (zone == "shelf" and highlighted))
	var shade := GOLD if ready_now else Color("#c7babc")
	if ready_now and cost < base_price:
		shade = MINT
	beat_badge(Vector2(23, 24), cost, shade)
	draw_paragraph(typeset, COPY)
	if qty > 0 or switching:
		var center_qty := Vector2(77, 22)
		draw_circle(center_qty, 22, BLACK, true, -1, true)
		if switching:
			pict("swap", center_qty, 14, GOLD)
		else:
			line_text(
				"×" + str(qty),
				Rect2(center_qty - Vector2(18, 19), Vector2(36, 38)),
				26,
				MINT if qty == db.rules.copies else GOLD,
				NUM
			)
	if mark:
		draw_colored_polygon(silhouette, Color("#10071e99"))
		if record:
			draw_circle(Vector2(123, 114), 115, Color("#10071e99"), true, -1, true)
		impact(Vector2(W / 2, H / 2), Vector2(86, 84), GOLD, 10)
		draw_circle(Vector2(W / 2, H / 2), 42, DARK, true, -1, true)
		pict("swap", Vector2(W / 2, H / 2), 29, GOLD)


func _portrait(edge: Color) -> void:
	var pts := PackedVector2Array(
		[
			Vector2(10, 30),
			Vector2(25, 13),
			Vector2(206, 9),
			Vector2(234, 28),
			Vector2(236, 182),
			Vector2(218, 205),
			Vector2(24, 211),
			Vector2(10, 196)
		]
	)
	var uv := PackedVector2Array()
	for p in pts:
		uv.append((p - Vector2(10, 2)) / 226.0)
	draw_colored_polygon(pts, Color.WHITE, uv, poster)
	pts.append(pts[0])
	draw_polyline(pts, BLACK, 4, true)
	if genre != "":
		brush(Rect2(112, 3, 116, 15), edge, "streak")


func _record(edge: Color) -> void:
	var c := Vector2(123, 114)
	if highlighted:
		draw_circle(c, 124, GOLD, true, -1, true)
	draw_circle(c, 119, BLACK, true, -1, true)
	draw_circle(c, 115, edge, true, -1, true)
	disc(c, 109, -.64, accent)
	for i in range(3):
		var radius := 82.0 + i * 8.0
		draw_arc(c, radius, 0, TAU, 64, Color("#403852"), 1.75, true)
	for a in [-.68, 2.46]:
		draw_arc(c, 93, a, a + .28, 16, Color("#9d95b7"), 24, true)
		draw_arc(c, 93, a + .33, a + .42, 10, Color("#d7dce8"), 24, true)
	portrait(db.cards[key].art, c, 71, edge)
	brush(Rect2(0, 182, W, 47), edge, "swipe")


func _nameplate(edge: Color) -> void:
	var musician := not record and not talent
	var width := 208.0 if musician else 261.0
	var cx := 99.0 if musician else 123.0
	var plate := Rect2(cx - width * .5, 177, width, 61)
	brush(plate, BLACK, "streak")
	var label := PAPER if genre.is_empty() and not talent else edge
	if not talent:
		kind_stamp(record, Vector2(32 if musician else 35, 208), 14, label, BLACK)
	var r := Rect2(52 if not talent else 25, 180, 126 if musician else 166 if record else 196, 53)
	line_text(title, r, 35, label if not musician else PAPER, FACE)
	if musician:
		heart_badge(Vector2(211, 207), points, points > db.cards[key].value)

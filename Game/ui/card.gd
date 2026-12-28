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


func _draw() -> void:
	var on_stage := zone == "stage"
	var r := Rect2(Vector2.ZERO, size)
	var edge := GOLD if talent else PAPER if not record else MINT
	if highlighted:
		round_box(r.grow(11), Color(GOLD, .26), 25)
		round_box(r.grow(6), GOLD, 22)
	round_box(Rect2(2, 9, W, H), Color("#0d071ed5"), 19, 3, BLACK)
	round_box(Rect2(0, 4, W, H), DARK, 17, 3, BLACK)
	round_box(r, edge, 16, 4, DARK)
	var photo := Rect2(10, 10, W - 20, 197)
	round_box(photo.grow(2.8), DARK, 7)
	if record:
		round_box(photo, accent.darkened(.13), 5)
		var center_disc := Vector2(W * .5, 110)
		disc(center_disc, 97, -.28, accent)
		portrait(db.cards[key].art, center_disc, 80, PAPER)
	else:
		var region := Rect2(0, 0, poster.get_width(), photo.size.y * poster.get_width() / photo.size.x)
		region.position.y = (poster.get_height() - region.size.y) * .28
		draw_texture_rect_region(poster, photo, region)
	round_box(Rect2(8, 207, W - 16, H - 215), PAPER, 8)
	var label := DARK if on_stage or record else accent
	var cx := 123.0 if record or talent else 106.0
	var w := 200.0 if record or talent else 172.0
	slash(Rect2(cx - w * .5, 182, w, 48), DARK, 12, 4, DARK)
	slash(Rect2(cx - w * .5 + 1, 183, w - 2, 45), label, 12)
	line_text(title, Rect2(cx - w * .5 + 11, 180, w - 22, 50), 33, MINT if record else PAPER if on_stage else DARK)
	if genre != "" and zone in ["shelf", "view"]:
		slash(Rect2(55, 3, 115, 38), DARK, 10)
		line_text(db.say("genre." + genre), Rect2(59, 4, 107, 37), 23, Color(db.rules.genres[genre]))
	if not record and not talent:
		var value_spot := Vector2(213, 205)
		heart_badge(value_spot, points, points > db.cards[key].value)
	var shade := GOLD if ready_now else Color("#c7babc")
	if ready_now and cost < base_price:
		shade = MINT
	beat_badge(Vector2(23, 24), cost, shade)
	draw_paragraph(typeset, COPY)
	if qty > 0 or switching:
		var center_qty := Vector2(W - 17, 19)
		draw_circle(center_qty, 24, BLACK, true, -1, true)
		draw_circle(center_qty, 20, MINT if qty == db.rules.copies else GOLD, true, -1, true)
		if switching:
			pict("swap", center_qty, 14, DARK)
		else:
			line_text(str(qty), Rect2(center_qty - Vector2(19, 21), Vector2(38, 41)), 30, DARK, NUM)
	if mark:
		round_box(r, Color("#10071e99"), 15)
		draw_circle(Vector2(W / 2, H / 2), 46, DARK, true, -1, true)
		pict("swap", Vector2(W / 2, H / 2), 32, GOLD)

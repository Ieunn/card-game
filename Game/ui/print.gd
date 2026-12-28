extends Control

# Shared print primitives. Coordinates are in the 1600 x 900 stage space.
const Media = preload("res://content/media.gd")
const DARK := Color("#171022")
const BLACK := Color("#0d0a17")
const PAPER := Color("#fff5df")
const GOLD := Color("#ffe432")
const PINK := Color("#ff3973")
const MINT := Color("#54f4d6")
const BLUE := Color("#7793ff")
const CREAM := Color("#ffe4a8")
const FAINT := Color("#c4b4cf")
const FULL := Rect2(0, 0, 1600, 900)
const FACE := preload("res://ui/type/headline.tres")
const NUM := preload("res://ui/type/score.tres")
const BODY := preload("res://ui/type/caption.tres")
static var _art: Dictionary = {}
static var _folder := ""
static var _boxes: Dictionary = {}
static var _paragraphs := {}


static func bold() -> Font:
	return BODY


static func art(id: String) -> Texture2D:
	if not _art.has(id):
		var custom := Media.texture(_folder, id)
		var path := "res://assets/art/" + id + (".png" if id == "logo" else ".webp")
		if custom:
			_art[id] = custom
		elif ResourceLoader.exists(path):
			_art[id] = load(path)
		else:
			push_warning("Missing image: " + id)
			_art[id] = preload("res://assets/art/star.webp")
	return _art[id]


static func warm(db) -> void:
	_folder = db.folder
	_art.clear()
	_paragraphs.clear()
	for key in db.cards:
		art(db.cards[key].art)
	for id in ["rooftops", "headliner", "player", "paint", "tear", "streak", "swipe"]:
		art(id)
	var faces := ["player"]
	for key in db.rules.leads:
		faces.append(db.rules.leads[key].portrait)
	for pack in db.shop.packs.values():
		if pack.type == "outfit":
			faces.append_array(pack.art.values())
	for face in faces:
		art(face)
		for suffix in ["_whoa", "_cheer", "_live"]:
			var key: String = face + suffix
			if (
				ResourceLoader.exists("res://assets/art/" + key + ".webp")
				or Media.locate(_folder, "art", key, ["webp", "png"]) != ""
			):
				art(key)


func round_box(r: Rect2, fill: Color, corner := 12, border := 0, rim := DARK) -> void:
	var key := hash([fill, corner, border, rim])
	var box: StyleBoxFlat
	if _boxes.has(key):
		box = _boxes[key]
	else:
		box = StyleBoxFlat.new()
		box.bg_color = fill
		box.set_corner_radius_all(corner)
		box.corner_detail = 10
		box.anti_aliasing_size = 1.3
		if border > 0:
			box.set_border_width_all(border)
			box.border_color = rim
		if _boxes.size() < 180:
			_boxes[key] = box
	draw_style_box(box, r)


func polygon(coords: Array, fill: Color, outline := 0.0, edge := DARK) -> void:
	var pts := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		pts.append(Vector2(coords[i], coords[i + 1]))
	draw_colored_polygon(pts, fill)
	if outline > 0:
		pts.append(pts[0])
		draw_polyline(pts, edge, outline, true)


func slash(r: Rect2, ink: Color, slope := 13.0, weight := 0.0, outline := DARK) -> void:
	polygon(
		[r.position.x + slope, r.position.y, r.end.x, r.position.y, r.end.x - slope, r.end.y, r.position.x, r.end.y],
		ink,
		weight,
		outline
	)


func line_text(
	t: String,
	r: Rect2,
	fs: int,
	color := PAPER,
	f: Font = FACE,
	align := HORIZONTAL_ALIGNMENT_CENTER,
	stroke := 0,
	outline := DARK
) -> void:
	if t == "":
		return
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if w > r.size.x and r.size.x > 0:
		fs = maxi(10, floori(fs * r.size.x / w))
		w = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x = r.position.x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		x += (r.size.x - w) * .5
	if align == HORIZONTAL_ALIGNMENT_RIGHT:
		x += r.size.x - w
	var p := Vector2(x, r.get_center().y + (f.get_ascent(fs) - f.get_descent(fs)) * .5).round()
	if stroke > 0:
		draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, stroke, outline)
	draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


static func compose(t: String, area: Vector2, fs: int, max_lines: int, gap: int) -> Dictionary:
	var key := [t, area, fs, max_lines, gap]
	if _paragraphs.has(key):
		return _paragraphs[key]
	var f := bold()
	var lines := PackedStringArray()
	var step := fs
	while fs >= 11:
		var body := TextParagraph.new()
		body.width = area.x - 1
		body.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		body.add_string(t, f, fs)
		lines.clear()
		for i in body.get_line_count():
			var seg := body.get_line_range(i)
			lines.append(t.substr(seg.x, seg.y - seg.x).strip_edges())
		step = roundi(fs * 1.13) + gap
		if lines.size() <= max_lines and step * lines.size() <= area.y + 3:
			break
		fs -= 1
	if _paragraphs.size() >= 1024:
		_paragraphs.clear()
	var layout := {"lines": lines, "size": fs, "step": step}
	_paragraphs[key] = layout
	return layout


func paragraph(t: String, r: Rect2, fs: int, color := DARK, max_lines := 2, gap := 1) -> void:
	draw_paragraph(compose(t, r.size, fs, max_lines, gap), r, color)


func draw_paragraph(layout: Dictionary, r: Rect2, color := DARK) -> void:
	var f := bold()
	var lines: PackedStringArray = layout.lines
	var step: int = layout.step
	var fs: int = layout.size
	var y := r.get_center().y - step * lines.size() * .5
	for i in lines.size():
		line_text(lines[i], Rect2(r.position.x, y + i * step, r.size.x, step), fs, color, f)


# The map is indexed by the actual localized title so changing copy never leaves stale lettering.
const LETTERS := {
	"联机对战": "type_online",
	"排练室": "type_training",
	"我的乐队": "type_collection",
	"唱片行": "type_store",
	"赢了！": "type_win",
	"输了": "type_loss",
	"爆场！": "type_loud",
	"绝杀！": "type_final"
}


func brush(r: Rect2, tint: Color, texture := "paint") -> void:
	draw_texture_rect(art(texture), r, false, tint)


func pasted(r: Rect2, color: Color, ink := BLACK, cut := 13.0) -> void:
	var x := r.position.x
	var y := r.position.y
	var w := r.end.x
	var h := r.end.y
	var v := minf(cut, minf(r.size.x, r.size.y) * .21)
	polygon(
		[
			x + v,
			y + 2,
			w - v * .5,
			y - 1,
			w,
			y + v * .8,
			w - 3,
			h - v,
			w - v * 1.4,
			h - 1,
			x + v * .4,
			h + 2,
			x,
			h - v,
			x + 2,
			y + v
		],
		color,
		3,
		ink
	)


func poster_panel(r: Rect2, base := Color("#23152f"), rim := PAPER) -> void:
	var back := Rect2(r.position + Vector2(3, 9), r.size)
	pasted(back.grow(4), BLACK, BLACK, 26)
	pasted(r.grow(4), rim, BLACK, 27)
	pasted(r, base, base, 26)
	for flip in [false, true]:
		var y := r.end.y - 62 if flip else r.position.y + 8
		var x := r.end.x - 163 if flip else r.position.x + 8
		for row in 4:
			for col in 10:
				var p := Vector2(x + col * 15.5 + (row % 2) * 5, y + row * 15.5)
				var ratio := row * 2 + col if flip else (3 - row) * 2 + 9 - col
				draw_circle(p, .6 + ratio * .26, Color(rim, .18), true, -1, true)


func lettering(
	caption: String, r: Rect2, color: Color, height: float, shadow := 0.0, rim := BLACK, align_left := false
) -> void:
	if not LETTERS.has(caption):
		line_text(
			caption,
			r,
			roundi(height * 1.17),
			color,
			NUM if caption.to_lower() != caption.to_upper() else FACE,
			HORIZONTAL_ALIGNMENT_LEFT if align_left else HORIZONTAL_ALIGNMENT_CENTER,
			int(shadow),
			rim
		)
		return
	var tx := art(LETTERS[caption])
	var span := tx.get_size()
	span *= minf(r.size.x / span.x, height / span.y)
	var box := Rect2(
		r.position.x if align_left else r.get_center().x - span.x * .5, r.get_center().y - span.y * .5, span.x, span.y
	)
	if shadow > 0:
		var bed := Rect2(box.position + Vector2(shadow * .32, shadow * .57), span)
		for i in 8:
			var pt := bed.position + Vector2.from_angle(i * TAU / 8.0) * shadow * .64
			draw_texture_rect(tx, Rect2(pt, span), false, rim)
	draw_texture_rect(tx, box, false, color)


func page_title(caption: String) -> void:
	draw_set_transform(Vector2(118, 65), -.038)
	brush(Rect2(-12, 7, 211, 33), PINK, "swipe")
	lettering(caption, Rect2(0, -41, 390, 78), Color.WHITE, 55, 6, BLACK, true)
	draw_set_transform(Vector2.ZERO)


func impact(c: Vector2, size: Vector2, tint: Color, spikes := 15, turn := 0.0) -> void:
	var pts := PackedVector2Array()
	for i in spikes * 2:
		var angle := turn + i * PI / spikes
		var d := (.83 + .16 * sin(i * 13.07)) if i % 2 == 0 else (.52 + .035 * cos(i * 5.3))
		pts.append(c + Vector2.from_angle(angle) * d * size)
	draw_colored_polygon(pts, tint)


func vinyl_shadow(c: Vector2, radius: float, tint: Color) -> void:
	draw_circle(c + Vector2(0, 4), radius + 4, BLACK, true, -1, true)
	draw_circle(c, radius + 2, tint, true, -1, true)
	draw_arc(c + Vector2(-2, 1), radius + 6, -3.51, -1.78, 21, tint, 2.4, true)
	draw_arc(c + Vector2(3, -1), radius + 4, .27, 1.23, 19, tint, 1.7, true)

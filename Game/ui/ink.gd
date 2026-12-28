extends Control

# Shared print primitives. Coordinates are in the 1600 x 900 stage space.
const Media = preload("res://content/media.gd")
const DARK := Color("#1c102a")
const BLACK := Color("#100b1b")
const PAPER := Color("#fff5df")
const GOLD := Color("#ffe432")
const PINK := Color("#ff3973")
const MINT := Color("#54f4d6")
const BLUE := Color("#7793ff")
const CREAM := Color("#ffe4a8")
const FAINT := Color("#c4b4cf")
const FULL := Rect2(0, 0, 1600, 900)
const FACE := preload("res://assets/fonts/SmileySans-Oblique.ttf")
const NUM := preload("res://assets/fonts/BarlowCondensed-BlackItalic.ttf")
const BODY := preload("res://assets/fonts/NotoSansSC.ttf")
static var _bold: FontVariation
static var _art: Dictionary = {}
static var _folder := ""
static var _boxes: Dictionary = {}
static var _paragraphs := {}


static func bold() -> Font:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = BODY
		_bold.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	return _bold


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
	for id in ["stage", "tourLead", "tourLogo", "player"]:
		art(id)
	var faces := ["player"]
	for key in db.rules.leads:
		faces.append(db.rules.leads[key].portrait)
	for face in faces:
		art(face)
		for suffix in ["_whoa", "_cheer"]:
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


func sparkle(c: Vector2, radius: float, color: Color, thick := .26, rot := 0.0, count := 4) -> void:
	if radius < 1.0:
		return
	var pts := PackedVector2Array()
	for i in count * 2:
		var dis := radius * (1.0 if i % 2 == 0 else thick)
		pts.append(c + Vector2.UP.rotated(rot + PI * i / count) * dis)
	draw_colored_polygon(pts, color)
	pts.append(pts[0])
	draw_polyline(pts, color, 1.0, true)


func heart(c: Vector2, w: float, color: Color, stroke := 0.0, edge := DARK) -> void:
	var pts := PackedVector2Array()
	for i in 48:
		var a := i * TAU / 48.0
		var s := sin(a)
		pts.append(
			c + Vector2(16 * s * s * s, 1.6 - 13 * cos(a) + 5 * cos(2 * a) + 2 * cos(3 * a) + cos(4 * a)) * w / 32.0
		)
	draw_colored_polygon(pts, color)
	pts.append(pts[0])
	draw_polyline(pts, edge if stroke > 0 else color, stroke if stroke > 0 else 1.0, true)


func disc(c: Vector2, radius: float, spin: float, label := PINK) -> void:
	draw_circle(c, radius, BLACK, true, -1, true)
	draw_arc(c, radius * .94, 0, TAU, 80, Color("#543158"), 1.7, true)
	for i in 5:
		var r := radius * (.51 + i * .082)
		for j in 2:
			var a := PI * j + spin + i * .05
			draw_arc(c, r, a, a + .48, 15, Color("#896384"), radius * .025, true)
	draw_circle(c, radius * .40, label, true, -1, true)
	draw_circle(c, radius * .11, DARK, true, -1, true)


func sleeve_back(pack: Dictionary, c: Vector2, factor: float) -> void:
	var rect := Rect2(c - Vector2(40, 54) * factor, Vector2(80, 108) * factor)
	var tint := Color(pack.accent)
	round_box(rect.grow(2 * factor), BLACK, 9 * factor)
	round_box(rect, tint, 7 * factor)
	round_box(rect.grow(-3 * factor), DARK, 6 * factor)
	disc(c, 34 * factor, .4, tint)
	portrait(pack.art.cover, c, 23 * factor, tint)
	sparkle(c + Vector2(-26, -39) * factor, 6 * factor, GOLD)
	sparkle(c + Vector2(26, 39) * factor, 6 * factor, GOLD)


func portrait(id: String, c: Vector2, r: float, rim: Color) -> void:
	var pts := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in 60:
		var d := Vector2.from_angle(TAU * i / 60.0)
		pts.append(c + d * r)
		uv.append(d * .49 + Vector2(.5, .5))
	draw_circle(c, r + 6, DARK, true, -1, true)
	draw_circle(c, r + 3, rim, true, -1, true)
	draw_colored_polygon(pts, Color.WHITE, uv, art(id))
	draw_arc(c, r, 0, TAU, 64, DARK, 2.5, true)


func beat_badge(mid: Vector2, cost: int, col := GOLD, radius := 29.0) -> void:
	var unit := radius / 29
	draw_circle(mid + Vector2(0, 2), radius + 4, DARK, true, -1, true)
	draw_circle(mid, radius, col, true, -1, true)
	draw_arc(mid, radius - 3.4 * unit, 3.39, 5.10, 22, Color(PAPER, .64), 2.9 * unit, true)
	line_text(
		str(cost),
		Rect2(mid - Vector2(radius, radius * 1.13), Vector2(radius * 2, radius * 2.13)),
		roundi(radius * 1.55),
		DARK,
		NUM
	)


func heart_badge(mid: Vector2, amount: int, bonus := false) -> void:
	heart(mid + Vector2(0, 3), 68, DARK, 4, DARK)
	heart(mid, 62, MINT if bonus else PINK, 3, DARK)
	line_text(
		str(amount),
		Rect2(mid - Vector2(26, 29), Vector2(52, 61)),
		37 if amount > 9 else 42,
		PAPER,
		NUM,
		HORIZONTAL_ALIGNMENT_CENTER,
		6
	)


func pict(kind: String, p: Vector2, radius: float, col := PAPER) -> void:
	var x := p.x
	var y := p.y
	var t := radius
	var weight := maxf(2, radius * .20)
	match kind:
		"disc":
			draw_circle(p, t, col, true, -1, true)
			draw_circle(p, t * .41, PAPER, true, -1, true)
			draw_circle(p, t * .15, col, true, -1, true)
			draw_arc(p, t * .73, -1.5, -.48, 12, PAPER, t * .1, true)
		"play":
			polygon([x - t * .43, y - t * .70, x + t * .78, y, x - t * .43, y + t * .70], col, weight * .60, col)
		"pause":
			for dx in [-.34, .34]:
				draw_rect(Rect2(x + (dx - .15) * t, y - .72 * t, t * .30, t * 1.44), col)
		"watch":
			round_box(Rect2(x - t * .86, y - t * .61, t * 1.72, t * 1.2), col, int(t * .21))
			polygon(
				[x - t * .19, y - t * .38, x + t * .45, y, x - t * .19, y + t * .38], PAPER if col == DARK else DARK
			)
		"settings":
			draw_arc(p, .58 * t, 0, TAU, 32, col, t * .25, true)
			for i in 8:
				var a := Vector2.from_angle(i * PI * .25)
				draw_line(p + a * t * .62, p + a * t * .9, col, t * .27, true)
			draw_circle(p, t * .2, col, true, -1, true)
		"menu":
			for i in [-1, 0, 1]:
				var off := Vector2(0, i * t * .53)
				draw_line(p + off - Vector2(t * .77, 0), p + off + Vector2(t * .77, 0), col, weight, true)
		"close":
			for i in [-1, 1]:
				var v := Vector2(t * .59, i * t * .59)
				draw_line(p - v, p + v, col, weight, true)
		"right", "left":
			var dir := 1 if kind == "right" else -1
			var dot := p + Vector2(t * .42 * dir, 0)
			for i in [-1, 1]:
				draw_line(
					dot + Vector2(t * .05 * dir, 0), p + Vector2(-dir * t * .27, i * t * .66), col, weight * 1.20, true
				)
		"back":
			draw_arc(p + Vector2(t * .15, t * .12), .59 * t, -PI * .5, PI * .72, 25, col, weight, true)
			draw_line(p + Vector2(t * .18, -t * .47), p + Vector2(-t * .6, -t * .47), col, weight, true)
			polygon([x - t * .86, y - t * .47, x - t * .24, y - .98 * t, x - t * .24, y + t * .03], col)
		"vol", "silent":
			polygon(
				[
					x - .84 * t,
					y - .28 * t,
					x - .52 * t,
					y - .28 * t,
					x - .02 * t,
					y - .74 * t,
					x - .02 * t,
					y + .74 * t,
					x - .52 * t,
					y + .28 * t,
					x - .84 * t,
					y + .28 * t
				],
				col
			)
			if kind == "silent":
				pict("close", p + Vector2(t * .61, 0), t * .5, col)
			else:
				for rr in [.4, .8]:
					draw_arc(p, t * rr, -.87, .87, 16, col, weight * .79, true)
		"collection":
			for i in [-1, 0, 1]:
				var cx: float = x + t * .49 * i
				polygon(
					[
						cx - t * .3 + i * t * .19,
						y - t * .72,
						cx + t * .3 + i * t * .19,
						y - t * .72,
						cx + t * .3,
						y + t * .7,
						cx - t * .3,
						y + t * .7
					],
					col,
					2,
					PAPER if col == DARK else DARK
				)
		"exit":
			draw_arc(p + Vector2.DOWN * t * .08, t * .68, -.96, PI + .96, 32, col, weight, true)
			draw_line(p + Vector2.UP * t * .91, p, col, weight, true)
		"heart":
			heart(p, t * 1.58, col)
		"mic":
			var tip := p + Vector2(t * .28, -t * .28)
			draw_circle(tip, t * .56, col, true, -1, true)
			polygon(
				[
					x - t * .71,
					y + t * .56,
					x - t * .55,
					y + t * .73,
					x + t * .35,
					y + t * .36,
					x - t * .34,
					y - t * .31
				],
				col
			)
			draw_line(
				tip - Vector2(.39, .39) * t,
				tip + Vector2(.39, .39) * t,
				GOLD if col == DARK else DARK,
				weight * .8,
				true
			)
		"edit":
			draw_line(p + Vector2(-.57, .50) * t, p + Vector2(.49, -.56) * t, col, weight * 1.93, true)
			draw_line(p + Vector2(.61, -.68) * t, p + Vector2(.78, -.85) * t, col, weight * 1.93, true)
		"swap":
			for i in [1, -1]:
				var cy: float = y + i * t * .36
				draw_line(Vector2(x - i * t * .80, cy), Vector2(x + i * t * .60, cy), col, weight, true)
				polygon([x + i * t * .89, cy, x + i * t * .28, cy - t * .4, x + i * t * .28, cy + t * .4], col)
		"check":
			draw_polyline(
				PackedVector2Array([p + Vector2(-.7, .01) * t, p + Vector2(-.18, .52) * t, p + Vector2(.76, -.56) * t]),
				col,
				weight * 1.3,
				true
			)
		"new":
			for d in [Vector2.RIGHT, Vector2.UP]:
				draw_line(p - d * t * .7, p + d * t * .7, col, weight, true)
		"replay":
			draw_arc(p, t * .74, -PI * .33, PI * 1.44, 34, col, weight * .85, true)
			polygon([x + .2 * t, y - t * .39, x + .32 * t, y - t * 1.03, x + t * .84, y - t * .35], col)
			pict("play", p, t * .57, col)
		_:
			sparkle(p, t * .87, col, .48, .20, 5)


func card_row(
	catalog, k: String, p: Rect2, base: Color, active: bool, copies: int, editing := false, swapping := false
) -> void:
	var data: Dictionary = catalog.cards[k]
	round_box(p, base, 7)
	var cy := p.get_center().y
	var height := p.size.y
	var photo := art(data.art)
	var rect := Rect2(p.end.x - 152, p.position.y, 83, height)
	var source := Rect2(0, photo.get_height() * .23, photo.get_width(), photo.get_width() * height / 83.0)
	draw_texture_rect_region(photo, rect, source)
	slash(Rect2(rect.position.x - 15, p.position.y, 23, height), base, 8)
	slash(Rect2(rect.end.x - 7, p.position.y, 21, height), base, 8)
	slash(Rect2(p.position.x + 6, p.position.y, 41, height), GOLD if not active else DARK, 7)
	line_text(
		str(data.cost),
		Rect2(p.position.x + 7, p.position.y - 1, 38, height),
		mini(29, int(height)),
		DARK if not active else PAPER,
		NUM
	)
	line_text(
		catalog.name_of(k),
		Rect2(p.position.x + 60, p.position.y, 161, height),
		mini(26, int(height * .81)),
		DARK if active else PAPER,
		FACE,
		HORIZONTAL_ALIGNMENT_LEFT
	)
	if active and editing:
		if swapping:
			pict("swap", Vector2(p.end.x - 30, cy), mini(14, int(height * .4)), DARK)
		else:
			draw_line(Vector2(p.end.x - 41, cy), Vector2(p.end.x - 19, cy), DARK, 4, true)
	elif copies > 1:
		line_text(
			"×" + str(copies),
			Rect2(p.end.x - 58, p.position.y, 51, height),
			mini(26, int(height)),
			DARK if active else GOLD,
			NUM
		)

extends "res://ui/shared/print.gd"

const PRICE_WIDTH := 48.0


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
	var unit := radius / 29.0
	draw_circle(mid + Vector2(0, 3 * unit), radius + 4 * unit, BLACK, true, -1, true)
	draw_circle(mid, radius + 3 * unit, BLACK, true, -1, true)
	draw_circle(mid, radius, col, true, -1, true)
	draw_arc(mid + Vector2(-2, -1) * unit, radius * 1.014, 3.24, 5.57, 24, col, 2.4 * unit, true)
	draw_arc(mid - Vector2(2, 1) * unit, radius * .88, 3.43, 4.45, 14, Color(PAPER, .87), 3.2 * unit, true)
	line_text(
		str(cost),
		Rect2(mid - Vector2(radius, radius * 1.04), Vector2.ONE * radius * 2),
		roundi(radius * 1.57),
		BLACK,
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


func genre_color(catalog, genre: String) -> Color:
	return Color(catalog.rules.genres[genre]) if catalog.rules.genres.has(genre) else PAPER


func insignia(genre: String, c: Vector2, radius: float, tone: Color) -> void:
	var x := c.x
	var y := c.y
	var r := radius
	match genre:
		"rock":
			polygon(
				[
					x + .13 * r,
					y - r,
					x + .88 * r,
					y - r,
					x + .09 * r,
					y - .16 * r,
					x + .71 * r,
					y - .2 * r,
					x - .67 * r,
					y + 1.09 * r,
					x - .22 * r,
					y + .16 * r,
					x - .85 * r,
					y + .26 * r
				],
				tone
			)
		"jazz":
			draw_line(c + Vector2(.18, -.81) * r, c + Vector2(.05, .45) * r, tone, .31 * r, true)
			draw_circle(c + Vector2(-.26, .5) * r, .46 * r, tone, true, -1, true)
			polygon(
				[x + .13 * r, y - r, x + .96 * r, y - .4 * r, x + .71 * r, y + .12 * r, x + .12 * r, y - .31 * r], tone
			)
		"electro":
			for i in 5:
				var v: float = r * [.25, .55, .92, .43, .25][i]
				var p := c + Vector2((i - 2) * r * .44, 0)
				draw_line(p + Vector2(.05 * r, -v), p + Vector2(-.05 * r, v), tone, r * .285, true)
		"pop":
			for i in 5:
				draw_circle(c + Vector2.UP.rotated(TAU * i / 5.0) * r * .55, r * .45, tone, true, -1, true)
			draw_circle(c, r * .25, BLACK, true, -1, true)
		_:
			var pts := PackedVector2Array(
				[
					c + Vector2.UP * r * .81,
					c + Vector2.RIGHT * r * .78,
					c + Vector2.DOWN * r * .81,
					c + Vector2.LEFT * r * .78,
					c + Vector2.UP * r * .81
				]
			)
			draw_polyline(pts, tone, r * .37, true)


func seal(catalog, genre: String, c: Vector2, radius: float, named := false) -> void:
	var tone := genre_color(catalog, genre)
	if named:
		var text: String = catalog.say("genre." + ("neutral" if genre.is_empty() else genre))
		var w := clampf(FACE.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 24, 62, 98)
		var p := Rect2(c.x - w - radius * .8, c.y - 17, w + radius, 34)
		brush(p.grow(4), BLACK, "tear")
		line_text(text, p.grow_individual(-7, 0, -radius * .93, 0), 22, tone)
	draw_circle(c, radius + 2, BLACK, true, -1, true)
	draw_arc(c, radius - .9, .88, 6.73, 39, tone, maxf(1.5, radius * .09), true)
	insignia(genre, c, radius * .66, tone)


func _row_price(tag: Rect2, price: int, record: bool, active: bool) -> void:
	var c := tag.get_center()
	var h := tag.size.y
	var ink := GOLD if record else BLACK
	if record:
		var r := h * .49
		draw_circle(c, r, BLACK, true, -1, true)
		draw_arc(c, r - 1, 0, TAU, 40, Color("#786d94"), 1.6, true)
		for start in [-.91, PI - .91]:
			draw_arc(c, r * .8, start, start + .58, 10, Color("#ddd4ef"), r * .16, true)
	else:
		var paper := DARK if active else GOLD
		slash(tag, paper, 5)
		draw_circle(Vector2(tag.position.x + 3, c.y), 4, DARK, true, -1, true)
		var seam := Color(PAPER if active else BLACK, .65)
		draw_dashed_line(tag.end - Vector2(8, h), tag.end - Vector2(13, 0), seam, 1.5, 3.5)
	var fs := mini(32, roundi(h * (.86 if record else .96)))
	tag.position -= Vector2(1 if record else 3, roundf(fs * .065))
	line_text(str(price), tag, fs, PAPER if active else ink, NUM)


func card_row(
	catalog, k: String, p: Rect2, base: Color, active: bool, copies: int, editing := false, swapping := false
) -> void:
	var data: Dictionary = catalog.cards[k]
	var genre: String = data.get("genre", "")
	var record := not data.has("value")
	var cy := p.get_center().y
	var h := p.size.y
	var x := p.position.x
	var y := p.position.y
	var front := BLACK if active else PAPER
	var edge := genre_color(catalog, genre)
	if record and not active:
		base = base.lerp(Color("#243265"), .65)
	var tag := Rect2(x, y, PRICE_WIDTH, h)
	slash(p.grow_individual(-PRICE_WIDTH * .5, 0, 0, 0) if record else p, base, 6)
	var photo := art(data.art)
	var rect := Rect2(p.end.x - 127, y, 81, h)
	var source := Rect2(0, photo.get_height() * .23, photo.get_width(), photo.get_width() * h / 81.0)
	draw_texture_rect_region(photo, rect, source)
	slash(Rect2(rect.position.x - 10, y, 20, h), base, 9)
	slash(Rect2(rect.end.x - 6, y, 16, h), base, 8)
	_row_price(tag, data.cost, record, active)
	var r := minf(13, h * .381)
	line_text(
		catalog.name_of(k),
		p.grow_individual(-PRICE_WIDTH - 11, 0, -168, 0),
		mini(26, int(h * .83)),
		front,
		FACE,
		HORIZONTAL_ALIGNMENT_LEFT
	)
	slash(Rect2(p.end.x - 161, y, 41, h), BLACK, 6)
	insignia(genre, Vector2(p.end.x - 141, cy), r, edge)
	if active and editing:
		if swapping:
			pict("swap", Vector2(p.end.x - 25, cy), r, DARK)
		else:
			draw_line(Vector2(p.end.x - 35, cy), Vector2(p.end.x - 16, cy), DARK, 4, true)
	elif copies > 1:
		line_text(
			"×" + str(copies), Rect2(p.end.x - 48, y, 44, h), mini(27, int(h * .85)), BLACK if active else GOLD, NUM
		)

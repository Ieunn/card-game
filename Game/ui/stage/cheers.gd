extends "res://ui/shared/ink.gd"

var desk
var flashes := []
var trail := []
var coins := []
var confetti := []
var dice := RandomNumberGenerator.new()


func _init() -> void:
	dice.seed = 217


func reset() -> void:
	flashes.clear()
	confetti.clear()
	coins.clear()
	trail.clear()
	queue_redraw()


func note(from: Vector2, to: Vector2, col: Color, delay := .0) -> void:
	var high := minf(from.y, to.y) - clampf(absf(to.x - from.x) * .25, 61, 137)
	if high < 132:
		high = 132
	var q := Vector2((from.x + to.x) * .5, high)
	trail.append({"a": from, "b": to, "c": q, "color": col, "age": -delay, "life": .35})


func add_hearts(pos: Vector2, count: int, totals: Array, side: int, stolen: bool, delay := 0.0) -> void:
	var goal: Vector2 = desk.meter.target(side)
	var start := pos
	if stolen:
		note(desk.meter.target(1 - side), pos, desk.meter.colors[side])
	var mid := start.lerp(goal, .5) + Vector2(70 if side == 0 else -70, -65)
	flashes.append(
		{"p": start, "n": count, "c": mid, "q": goal, "totals": totals, "side": side, "age": -delay, "life": .46}
	)


func burst(c: Vector2, col: Color, large: bool = false) -> void:
	if desk.app.prefs.reduced:
		return
	var n := 55 if large else 10
	var palette := [PINK, MINT, BLUE, GOLD, PAPER, col]
	for i in n:
		var vel := Vector2.from_angle(dice.randf_range(-PI * .99, -PI * .01)) * dice.randf_range(130, 420)
		var color: Color = palette[i % palette.size()]
		confetti.append(
			{
				"p": c,
				"v": vel * (1.95 if large else 1.0),
				"size": dice.randf_range(6, 13),
				"c": color,
				"age": 0.0,
				"life": dice.randf_range(1.2, 2.0) if large else .51,
				"spin": dice.randf_range(-11, 11),
				"shape": i % 5
			}
		)


func coin(at: Vector2, event: Dictionary) -> float:
	var turned: bool = event.get("lucky", false)
	var lag: float = db.tempo.coin_turn if turned else db.tempo.coin_reveal
	if turned and not coins.is_empty() and coins[-1].hold:
		at = coins.pop_back().p
	coins.append(
		{
			"p": at,
			"hit": event.hit,
			"age": 0.0,
			"hold": event.get("hold", false),
			"turned": turned,
			"lag": lag,
			"life": INF if event.get("hold", false) else lag + .36
		}
	)
	desk.app.sound.fx("token", 0, 1.32 if turned else 1.0)
	return lag


func _advance(items: Array, dt: float) -> void:
	var kept := 0
	for item in items:
		item.age += dt
		if item.age <= item.life:
			items[kept] = item
			kept += 1
	if kept != items.size():
		items.resize(kept)


func tick(dt: float) -> void:
	if flashes.is_empty() and confetti.is_empty() and trail.is_empty() and coins.is_empty():
		return
	# Land scores in creation order, including when a single tick crosses several deadlines.
	for f in flashes:
		if f.age < .40 and f.age + dt >= .40:
			desk.meter.land(f.totals)
			desk.app.sound.fx("tick", -2, 1.1 + minf(.52, f.n * .095))
	_advance(flashes, dt)
	_advance(confetti, dt)
	_advance(trail, dt)
	for o in coins:
		if o.age < o.lag and o.age + dt >= o.lag and not o.hold:
			desk.coin_landed(o.hit)
			desk.app.sound.fx("beat", 0, 1.35 if o.hit else .65)
			if o.hit:
				burst(o.p, GOLD)
	_advance(coins, dt)
	queue_redraw()


func _arc(p: Vector2, q: Vector2, c: Vector2, t: float) -> Vector2:
	return p.lerp(c, t).lerp(c.lerp(q, t), t)


func _mic(at: Vector2, tilt: float, color: Color) -> void:
	draw_set_transform(at, tilt)
	polygon([-8, 2, -5, 32, 5, 32, 8, 2], PAPER, 3.0, DARK)
	draw_line(Vector2(-6, 14), Vector2(6, 14), color, 5, true)
	draw_circle(Vector2(0, -7), 14, DARK, true, -1, true)
	draw_circle(Vector2(0, -7), 11, color, true, -1, true)
	draw_line(Vector2(-10, -6), Vector2(10, -6), DARK, 3.5, true)
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	var still: bool = desk.app.prefs.reduced
	for t in trail:
		if t.age < 0 or still:
			continue
		var tail := clampf((t.age - .22) / .13, 0, 1)
		var head := clampf(t.age / .21, 0, 1)
		for i in 23:
			var k := float(i) / 22.0
			if k >= tail and k < head:
				draw_circle(_arc(t.a, t.b, t.c, k), 3.7, t.color, true, -1, true)
		var tip := _arc(t.a, t.b, t.c, head)
		if head < 1.0:
			_mic(tip, head * TAU * .83 + .47, t.color)
		else:
			sparkle(tip, 17, t.color)
	for f in flashes:
		if f.age < 0:
			continue
		var u := clampf((f.age - .14) / .27, 0, 1)
		var k := u * u * (3 - 2 * u)
		var pos: Vector2 = f.p if still else _arc(f.p, f.q, f.c, k)
		var s: float = 60 - 34 * k + (0.0 if still else 8 * sin(f.age * 17.0))
		var col: Color = desk.meter.colors[f.side]
		heart(pos + Vector2(1, 3), s + 5, DARK)
		heart(pos, s, col, 3, PAPER)
		if u < .70:
			line_text(str(f.n), Rect2(pos.x - 22, pos.y - 29, 44, 55), 34, DARK if f.side else PAPER, NUM)
	for c in coins:
		var spin: float = clampf(c.age / c.lag, 0, 1)
		var px: Vector2 = c.p - Vector2(0, 0 if still else sin(spin * PI) * (43 if c.turned else 76))
		var angle := PI * (1.0 + spin if c.turned else spin * (4 if c.hit else 5))
		var sx := 1.0 if still else .12 + .88 * absf(cos(angle))
		draw_set_transform(px, 0, Vector2(sx, 1))
		var face: bool = c.hit if spin >= 1.0 else c.turned == false if still else cos(angle) >= 0
		var col := GOLD if face else FAINT
		draw_circle(Vector2(0, 5), 52, DARK, true, -1, true)
		draw_circle(Vector2.ZERO, 48, col, true, -1, true)
		draw_arc(Vector2.ZERO, 40, 0, TAU, 40, DARK, 3, true)
		pict("star" if face else "close", Vector2.ZERO, 35, DARK)
		draw_set_transform(Vector2.ZERO)
		if c.age >= c.lag:
			line_text(
				db.say("heads" if c.hit else "tails"),
				Rect2(px.x - 77, px.y + 42, 154, 50),
				29,
				PAPER,
				FACE,
				HORIZONTAL_ALIGNMENT_CENTER,
				8
			)
	for p in confetti:
		var t: float = p.age
		var pos: Vector2 = p.p + p.v * t + Vector2.DOWN * 620 * t * t
		var s: float = p.size * minf(1, (p.life - t) * 5)
		if p.shape == 0:
			sparkle(pos, s, p.c, .31, t * p.spin)
		else:
			var rod := Vector2.from_angle(p.spin * t) * s * .65
			draw_line(pos - rod, pos + rod, p.c, maxf(1, s * .49), true)

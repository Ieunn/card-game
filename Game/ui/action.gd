extends "res://ui/ink.gd"

signal activated
signal entered

var title := ""
var icon := ""
var fill := PAPER
var ink := DARK
var skin := "ticket"
var fs := 32
var tilt := 0.0
var lift := 0.0
var over := false
var down := false
var locked := false
var photo := ""
var partner := ""
var tag := ""
var quote := ""
var _motion := 1.0


func setup(r: Rect2, caption: String, mode: String, base: Color, mark: String, font_size: int, angle := 0.0) -> void:
	position = r.position
	size = r.size
	pivot_offset = size * .5
	title = caption
	skin = mode
	fill = base
	icon = mark
	fs = font_size
	tilt = angle
	rotation_degrees = tilt
	ink = DARK if base.get_luminance() > .36 else PAPER
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	accessibility_name = caption
	mouse_entered.connect(_over.bind(true))
	mouse_exited.connect(_over.bind(false))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	set_process(false)
	queue_redraw()


func _over(state: bool) -> void:
	over = state
	if locked:
		return
	if over:
		entered.emit()
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	var target := 1.0 if over and not locked else 0.0
	lift = move_toward(lift, target, delta * 9)
	scale = Vector2.ONE * (1.0 + lift * .036 * _motion - (.05 if down else .0))
	rotation_degrees = tilt - lift * .7 * _motion
	if lift == target:
		set_process(false)
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if locked:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if e.pressed:
			down = true
			set_process(true)
		else:
			var ok := down and Rect2(Vector2.ZERO, size).has_point(e.position)
			down = false
			set_process(true)
			if ok:
				activated.emit()
	elif e.is_action_pressed("ui_accept") and has_focus():
		accept_event()
		activated.emit()


func _draw() -> void:
	var c := size * .5
	var active := over or has_focus()
	var bg := fill.lightened(.13) if active else fill
	var front := ink
	var r := Rect2(Vector2.ZERO, size)
	if locked:
		modulate = Color(1, 1, 1, .42)
	if skin == "duo":
		portrait(photo, Vector2(91, 91), 83, GOLD)
		portrait(partner, Vector2(177, 155), 64, GOLD if active else PAPER)
		sparkle(Vector2(28, 27), 17, GOLD, .38, .23)
		var badge := Vector2(215, 199)
		draw_circle(badge, 26, DARK, true, -1, true)
		draw_circle(badge, 22, PAPER if active else GOLD, true, -1, true)
		pict("play", badge + Vector2(1, 0), 15, DARK)
		return
	if skin == "circle":
		draw_circle(c + Vector2(0, 4), c.x + 1, BLACK, true, -1, true)
		draw_circle(c, c.x, GOLD if active else PAPER, true, -1, true)
		draw_circle(c, c.x - 3.1, DARK, true, -1, true)
		pict(icon, c, c.x * .7, GOLD if active else PAPER)
		return
	if skin == "tag":
		if active:
			slash(r.grow(2), GOLD, 10.0)
		front = DARK if active else PAPER
	elif skin == "label":
		front = GOLD if active else PAPER
	elif skin == "parade":
		var sh := r
		sh.position += Vector2(1, 7)
		slash(sh, BLACK, 18, 5)
		slash(r, bg, 18, 5)
		for k in range(3) if size.x > 280 else []:
			var x: float = size.x - 28 - k * 9
			polygon(
				[
					x,
					c.y - size.y * .25,
					x + 4,
					c.y - size.y * .25,
					x - 6,
					c.y + size.y * .25,
					x - 10,
					c.y + size.y * .25
				],
				Color(ink, .24)
			)
	elif skin == "profile":
		round_box(Rect2(2, 6, size.x, size.y), BLACK, 17)
		round_box(r, bg, 17, 4, DARK)
		portrait(photo, Vector2(size.x * .5, size.y * .322), size.y * .251, DARK)
		slash(Rect2(size.x * .5 - 54, size.y * .487, 108, 36), DARK, 9)
		line_text(tag, Rect2(size.x * .5 - 48, size.y * .487, 96, 36), 21, PAPER, bold())
		line_text(title, Rect2(0, .62 * size.y, size.x, .18 * size.y), fs, ink)
		line_text(quote, Rect2(13, .812 * size.y, size.x - 26, .12 * size.y), 22, ink, bold())
		return
	else:
		round_box(Rect2(1, 5, size.x, size.y), BLACK, 16)
		round_box(r, bg, 16, 3, DARK)
		if active:
			round_box(r.grow(1), Color.TRANSPARENT, 17, 3, GOLD)
	if icon != "":
		if title == "":
			pict(icon, c, size.y * .33, front)
			return
		var iw := minf(fs * .61, size.y * .33)
		var tw := minf(size.x - iw * 2 - 26, FACE.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		var center_x := c.x - tw * .5 - 5 - (9 if skin == "parade" and size.x > 280 else 0)
		pict(icon, Vector2(center_x, c.y), iw, front)
		r = Rect2(center_x + iw + 9, 0, tw + 4, size.y)
	else:
		r = r.grow_individual(-10, 0, -10, 0)
	line_text(title, r, fs, front)

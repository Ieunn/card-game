extends "res://ui/ink.gd"

signal activated
signal entered

var title := ""
var latin := false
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
	var active := (over or has_focus()) and not locked
	var bg := fill.lightened(.09) if active else fill
	var front := ink
	var r := Rect2(Vector2.ZERO, size)
	modulate.a = .52 if locked else 1.0
	match skin:
		"avatar":
			portrait(photo, c, c.x - 5, GOLD if active else PAPER)
			if active:
				draw_arc(c, c.x + 2, .4, 4.36, 30, GOLD, 3, true)
			return
		"circle":
			vinyl_shadow(c, c.x - 1, GOLD if active else PAPER)
			draw_circle(c, c.x - 3, DARK, true, -1, true)
			pict(icon, c, c.x * .71, GOLD if active else PAPER)
			return
		"flyer":
			_flyer(r, active)
			return
		"filter":
			var selected := fill != DARK
			front = BLACK if selected else GOLD if active else PAPER
			if selected or active:
				brush(r.grow(2), fill if selected else Color("#493153"), "paint")
			if icon != "" and (icon.begins_with("genre.") or icon in ["record", "singer"]):
				var p := Vector2(25, c.y)
				if icon.begins_with("genre."):
					insignia(icon.get_slice(".", 1), p, 13, front)
				else:
					kind_stamp(icon == "record", p, 12, front, fill)
				line_text(title, Rect2(41, 0, size.x - 49, size.y), fs, front, NUM if latin else FACE)
				return
		"tag":
			if active:
				brush(r.grow(3), GOLD, "swipe")
			front = DARK if active else PAPER
		"label":
			front = GOLD if active else PAPER
		"parade":
			var back := Rect2(1, 6, size.x, size.y)
			brush(back.grow(8), BLACK, "streak")
			brush(back.grow(3), PINK if active else BLACK, "paint")
			brush(r.grow(5), bg, "paint")
			if active:
				for i in 3:
					var v := Vector2.from_angle(-.91 + i * .38)
					var p := Vector2(size.x - 13, size.y * .25)
					draw_line(p + v * 15, p + v * (38 - 6 * i), GOLD, 3.4, true)
		_:
			brush(Rect2(1, 4, size.x, size.y).grow(3), BLACK, "tear")
			brush(r.grow(1), GOLD if active and fill != GOLD else bg, "tear")
			if active:
				front = BLACK
	var face := NUM if title.is_valid_int() or latin and skin != "label" else FACE
	var margin := minf(16, size.x * .09)
	if icon != "":
		if title == "":
			pict(icon, c, size.y * .33, front)
			return
		var iw := minf(fs * .57, size.y * .302)
		var tw := minf(
			size.x - iw * 2 - margin * 2 - 10, face.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		)
		var center_x := c.x - tw * .5 - 5
		pict(icon, Vector2(center_x, c.y), iw, front)
		r = Rect2(center_x + iw + 9, 0, tw + 4, size.y)
	else:
		r = r.grow_individual(-margin, 0, -margin, 0)
	line_text(title, r, fs, front, face)


func _flyer(r: Rect2, active: bool) -> void:
	var primary := fill == GOLD
	var front := BLACK if active or primary else Color.WHITE
	var paint := GOLD if primary or active else BLACK
	var wide := r.grow_individual(17, 4, 17, 4)
	var offset := Vector2(6 if primary else 3, 5)
	brush(Rect2(wide.position + offset, wide.size), BLACK if primary or active else PINK, "streak")
	brush(wide, paint, "paint")
	lettering(title, r.grow_individual(-30, 0, -30, 0), front, size.y * .55)
	if primary or active:
		var side := Vector2(19, size.y * .48)
		impact(side, Vector2(31, 36), PINK, 8, -.3)
		draw_circle(side, 16, BLACK, true, -1, true)
		pict("play", side, 12, Color.WHITE)
		var tip := Vector2(size.x - 23, size.y * .58)
		for i in 3:
			var p := tip - Vector2(i * 10, 0)
			draw_line(p + Vector2(6, -13), p + Vector2(-3, 10), BLACK, 4.5, true)

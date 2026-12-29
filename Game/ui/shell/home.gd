extends "res://ui/shared/panel.gd"

const BILL := [
	["online", 173, 454, 431, 89, GOLD],
	["training", 194, 548, 355, 78, PAPER],
	["collection", 148, 628, 411, 79, PAPER],
	["store", 166, 711, 340, 78, PAPER]
]
var time := 0.0
var elapsed := 0.0
var eye := Vector2.ZERO
var movement := Vector2.ZERO
var still := false
var intro: bool


func _init(first_visit: bool = true) -> void:
	intro = first_visit


func build() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = MOUSE_FILTER_PASS
	still = app.prefs.reduced
	elapsed = 1 if still or not intro else 0
	for i in BILL.size():
		var row: Array = BILL[i]
		var box := Rect2(row[1], row[2], row[3], row[4])
		var button = btn(row[0], box, db.say(row[0]), "flyer", row[5], "", 45 if i == 0 else 39, -2.7)
		if intro and not still:
			button.position.x = -530
			var motion: Tween = button.create_tween()
			(
				motion
				. tween_property(button, "position:x", box.position.x, .31)
				. set_delay(.19 + i * .052)
				. set_trans(Tween.TRANS_BACK)
				. set_ease(Tween.EASE_OUT)
			)
	circle("exit", Vector2(53, 846), "exit", "exit", 51)
	circle(
		"mute", Vector2(1455, 61), "silent" if app.prefs.muted else "vol", "unmute" if app.prefs.muted else "mute"
	)
	circle("settings", Vector2(1532, 61), "settings", "settings")
	var avatar = btn("profile", Rect2(1329, 22, 79, 79), "", "avatar")
	var band: Dictionary = {} if app.player.Bands.is_empty() else app.player.Bands[app.player.Selected]
	avatar.photo = db.portrait_of(band.lead, app.player.Wardrobe.worn) if not band.is_empty() else "player"
	avatar.accessibility_name = db.say("profile")


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		eye = (e.position - FULL.get_center()) / Vector2(800, 450)


func _process(delta: float) -> void:
	if app.overlay:
		return
	var refresh: bool = still != app.prefs.reduced
	still = app.prefs.reduced
	if not still:
		time += delta
	elapsed += delta
	movement = movement.lerp(Vector2.ZERO if still else eye, 1.0 - exp(-delta * 6))
	if not still or refresh or elapsed < 1.2 or movement.length() > .01:
		queue_redraw()


func _draw() -> void:
	var beat: float = 0.0 if still else app.sound.beat()
	var settle := pow(1.0 - clampf(elapsed / .58, 0, 1), 3.0)
	var zoom: float = 1.024 + settle * .065
	draw_set_transform(FULL.get_center() * (1 - zoom) - movement * 9.0, 0, Vector2.ONE * zoom)
	draw_texture_rect(art("rooftops"), FULL, false)
	if not still:
		_sky()
		_speakers(beat)
	var arrival := clampf((elapsed - .055) / .315, 0, 1)
	var size_factor := .72 + .28 * arrival + sin(PI * arrival) * .13 + beat * .007
	var center := Vector2(420, 232) + movement * 7 - Vector2(112 * (1 - arrival), 0)
	draw_set_transform(center, -.02 - .11 * (1 - arrival), Vector2.ONE * size_factor)
	var artwork: String = db.say("logo.art")
	if not artwork.is_empty():
		var rect := Rect2(-372, -202, 744, 414)
		draw_texture_rect(art(artwork), rect, false, Color(1, 1, 1, arrival))
		if elapsed > .26 and elapsed < .55 and not still:
			var f := (elapsed - .26) / .29
			var x := lerpf(-411, 326, f)
			draw_line(Vector2(x, 193), Vector2(x + 125, -198), Color(Color.WHITE, .78 * sin(f * PI)), 6, true)
	else:
		draw_set_transform(center, -.107, Vector2.ONE * size_factor)
		line_text(
			db.say("logo.top"),
			Rect2(-366, -193, 649, 168),
			157,
			Color.WHITE,
			NUM,
			HORIZONTAL_ALIGNMENT_CENTER,
			20,
			BLACK
		)
		line_text(
			db.say("logo.bottom"),
			Rect2(-217, -79, 549, 232),
			220,
			Color.WHITE,
			NUM,
			HORIZONTAL_ALIGNMENT_CENTER,
			22,
			BLACK
		)
		brush(Rect2(-282, 154, 503, 30), PINK, "streak")
	draw_set_transform(Vector2.ZERO)


func _speakers(beat: float) -> void:
	for i in 2:
		var c := Vector2(968, 390) if i == 0 else Vector2(1228, 352)
		var r := 51.0 if i == 0 else 59.0
		draw_set_transform(FULL.get_center() * (1 - 1.024) - movement * 9.0 + c * 1.024, -.12, Vector2(.83, 1.0))
		if elapsed > .55:
			draw_arc(Vector2.ZERO, r + 6.6 * beat, -1.5, .9, 32, Color(MINT, .21 * beat), 2.2, true)
			draw_arc(Vector2.ZERO, r + 7.1 * beat, 1.1, 4.39, 32, Color(PINK, .43 * beat), 3, true)
			if beat > .6:
				for j in 2:
					var d := Vector2.from_angle(-.58 - 2.28 * i + j * .5)
					draw_line(d * r * 1.47, d * r * (1.02 + beat * .72), Color(PAPER, (beat - .6) * 1.72), 4, true)


func _sky() -> void:
	for j in 5:
		var t := time + j * 1.7
		var loc := Vector2(fposmod(722 + time * 20 + j * 47, 1840) - 167, 118 + j * 27 + sin(t) * 6.2)
		var up := sin(time * 3 + j * .63) * 4.0
		var pts := PackedVector2Array(
			[
				loc + Vector2(-10, up - 4),
				loc + Vector2(-4, up * .7 - 2),
				loc,
				loc + Vector2(4, up * .6 - 4),
				loc + Vector2(11, up - 6)
			]
		)
		draw_polyline(pts, Color("#fff8e7cc"), 2, true)
	for j in 5:
		var p: Vector2 = [
			Vector2(767, 350), Vector2(1078, 25), Vector2(865, 550), Vector2(1380, 458), Vector2(343, 656)
		][j]
		var glint := maxf(0, sin(time * 2.2 + 2.4 * j) - .8) * 100.0
		sparkle(p, glint, Color.WHITE, .15, .08 + j * .6)

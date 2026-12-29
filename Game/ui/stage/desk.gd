extends "res://ui/shared/panel.gd"

const CardLayer = preload("res://ui/stage/card_layer.gd")
const Motion = preload("res://ui/stage/motion.gd")
const Cues = preload("res://ui/stage/cues.gd")
const Formation = preload("res://ui/stage/formation.gd")
const Meter = preload("res://ui/stage/scoreboard.gd")
const Lights = preload("res://ui/stage/spotlights.gd")
const Cheers = preload("res://ui/stage/cheers.gd")
const Pointer = preload("res://ui/stage/pointer.gd")
const Piles = preload("res://ui/stage/piles.gd")
const Stand = preload("res://ui/stage/stand.gd")
var gig
var cards: CardLayer
var state := {}
var cues
var tossed := []
var meter
var lights
var effects
var pointer
var stand
var piles
var pulse := 0.0
var time := 0.0
var flick := 0.0
var source := -1
var focused := -1
var message := ""
var message_time := 0.0
var message_pos := Vector2.ZERO
var hero_fx := 0.0
var temporary := []
var beat_fx := 0.0
var motion_left := 0.0


func build() -> void:
	gig = app.gig
	lights = _layer(Lights.new(), -2)
	cards = CardLayer.new(db)
	add_child(cards)
	cues = Cues.new(self)
	pointer = Pointer.new(self)
	meter = _layer(Meter.new(), 30)
	effects = _layer(Cheers.new(), 55, TEXTURE_FILTER_PARENT_NODE)
	piles = _layer(Piles.new(), 40)
	stand = _layer(Stand.new(), 41)
	mouse_filter = MOUSE_FILTER_PASS
	header()


func _layer(node, level: int, filtering := TEXTURE_FILTER_LINEAR_WITH_MIPMAPS):
	node.desk = self
	node.db = db
	node.size = FULL.size
	node.mouse_filter = MOUSE_FILTER_IGNORE
	node.texture_filter = filtering
	node.z_index = level
	add_child(node)
	return node


func header() -> void:
	for k in ["pause_menu", "skip", "mute"]:
		_remove(k)
	circle("pause_menu", Vector2(63, 61), "menu", "pause")
	if gig.mode == "lesson":
		btn("skip", Rect2(1316, 32, 165, 56), db.say("skip"), "ticket", PAPER, "", 27, -1)
	circle(
		"mute", Vector2(1534, 61), "silent" if app.prefs.muted else "vol", "unmute" if app.prefs.muted else "mute"
	)
	for k in ["pause_menu", "skip", "mute"]:
		if actions.has(k):
			actions[k].z_index = 90


func _remove(k: String) -> void:
	if not actions.has(k):
		return
	remove_child(actions[k])
	actions[k].queue_free()
	actions.erase(k)


func controls() -> void:
	animate_cards()
	for k in temporary:
		_remove(k)
	temporary = []
	if gig.finished or gig.state == "end" or gig.spectating():
		return
	if opening() and playable():
		var s: String = db.say("keep") if tossed.is_empty() else db.say("swap.n", {"n": db.number(tossed.size())})
		btn("keep", Rect2(633, 714, 334, 80), s, "parade", GOLD, "", 40, -1)
	elif not opening() and cards.offers.is_empty():
		if playable() and gig.session.CanPass:
			btn("pass", Formation.ACTION, db.say("pass"), "parade", GOLD, "mic", 39, -2)
		if gig.can_undo():
			circle("undo", Vector2(70, 820), "back", "undo", 55)
	for k in actions:
		if k in ["pause_menu", "skip", "mute"]:
			continue
		actions[k].z_index = 79
		temporary.append(k)


func ignore_pointer(flag: bool) -> void:
	for b in actions.values():
		b.mouse_filter = MOUSE_FILTER_IGNORE if flag else MOUSE_FILTER_STOP


func _activate(key: String) -> void:
	match key:
		"pass":
			if actions.has("pass"):
				gig.pass_turn()
		"keep":
			gig.keep(tossed)
		_:
			super._activate(key)


func _input(e: InputEvent) -> void:
	if app.overlay or app.exiting or gig.finished:
		return
	if e is InputEventMouseButton or e is InputEventMouseMotion:
		pointer.event(e)
		animate_cards()


func key_input(code: Key) -> void:
	animate_cards()
	if gig.spectating():
		return
	match code:
		KEY_Z:
			if gig.can_undo():
				gig.undo()
		KEY_R:
			app.navigate.emit("speed")
		KEY_ENTER, KEY_SPACE:
			if playable() and cards.offers.is_empty():
				_activate("keep" if opening() else "pass")
		_:
			if not playable():
				return
			if code >= KEY_1 and code <= KEY_9:
				var row: Array = cards.offers if not cards.offers.is_empty() else cards.stage if pointer.selected != -1 else cards.hand
				if code - KEY_1 < row.size():
					pointer.press_card(row[code - KEY_1].uid)
			elif not opening() and cards.offers.is_empty():
				var i: int = [KEY_Q, KEY_W, KEY_E, KEY_T, KEY_Y].find(code)
				if i >= 0 and i < cards.stage.size():
					pointer.press_card(cards.stage[i].uid)


func cancel() -> bool:
	animate_cards()
	return pointer.cancel()


func apply_setting(key: String) -> void:
	match key:
		"lang":
			localize()
		"motion":
			animate_cards()
			lights.queue_redraw()
			meter.refresh()
		"pace":
			controls()
		_:
			super.apply_setting(key)


func localize() -> void:
	header()
	controls()
	cards.localize()
	meter.refresh()
	piles.queue_redraw()
	stand.queue_redraw()


func playable() -> bool:
	return gig.human() and gig.state == "idle" and not gig.finished and not app.overlay


func opening() -> bool:
	return state.get("opening", false) and not gig.spectating()


func visible_side() -> int:
	return state.side if gig.spectating() else 0


func reset(snapshot: Dictionary) -> void:
	cards.reset()
	tossed.clear()
	pointer.clear()
	message_time = 0.0
	state = snapshot
	meter.reset(snapshot)
	effects.reset()
	hero_fx = 0
	flick = 0
	source = -1
	focused = -1
	sync(true)


func sync(immediate := false) -> void:
	animate_cards()
	piles.queue_redraw()
	cards.sync(state, opening(), immediate or app.prefs.reduced)
	Motion.update(self, 0, immediate)


func ready_action() -> void:
	source = -1
	focused = -1
	hero_fx = 0
	pointer.clear()
	cards.clear_offer()
	if not gig.table.offers.is_empty() and (gig.human() or gig.spectating()):
		cards.show_offer(gig.table.offers[0])
		app.sound.fx("reveal", -3)
	controls()
	piles.queue_redraw()
	stand.queue_redraw()


func choose_card(uid: int) -> void:
	if opening():
		var idx := cards.hand.find(cards.pieces[uid])
		if idx < 0:
			return
		if idx in tossed:
			tossed.erase(idx)
		else:
			tossed.append(idx)
		cards.pieces[uid].mark = idx in tossed
		cards.pieces[uid].queue_redraw()
		app.sound.fx("flip", -3)
		controls()
	elif not cards.offers.is_empty():
		var i := -uid - 10
		if i >= 0 and i < cards.offers.size():
			gig.pick(cards.offers[i].key)


func reject(uid: int, reason: String) -> void:
	message = reason
	message_pos = where(uid) + Vector2(0, -129)
	message_pos.x = clampf(message_pos.x, 170, 1430)
	message_pos.y = clampf(message_pos.y, 146, 592)
	message_time = db.tempo.notice
	app.sound.fx("miss", -8)


func where(uid: int) -> Vector2:
	if uid == 0:
		return Formation.SKILL.get_center() if state.side == 0 else meter.face(1) + Vector2(27, 106)
	return cards.where(uid)


func begin_move(move: String) -> void:
	pointer.clear()
	cards.begin_move()
	message_time = 0.0
	for k in temporary:
		actions[k].visible = false
	if move == "pass":
		app.sound.fx("swipe", -3)
	if move == "open":
		for c in cards.hand:
			c.mark = false
			c.queue_redraw()
		tossed = []
		app.sound.fx("slap", -2)
	if move == "pick":
		app.sound.fx("flip")


func settle(snapshot: Dictionary) -> void:
	state = snapshot
	cards.clear_temp(not app.prefs.reduced, gig.get_speed())
	sync()
	if state.turn != meter.turn:
		meter.reset(state)
	if effects.flashes.is_empty() and meter.scores != state.hearts:
		meter.land(state.hearts)


func coin_landed(hit: bool) -> void:
	if not hit:
		meter.react(1 - state.side, .61)


func celebrate() -> void:
	lights.flash = 1.0
	lights.flash_color = meter.colors[state.side]
	effects.burst(Vector2(379, 471), GOLD, true)
	effects.burst(Vector2(1221, 471), meter.colors[state.side], true)
	app.sound.fx("crowd", -3)


func animate_cards() -> void:
	motion_left = db.tempo.card_settle


func step(dt: float) -> void:
	time += dt if not app.prefs.reduced else 0
	pulse = 0.0 if app.prefs.reduced else app.sound.beat()
	meter.tick(dt)
	effects.tick(dt)
	lights.tick(dt)
	piles.hovered = pointer.area == "pile"
	pointer.dwell += dt / gig.get_speed()
	var notice := message_time > 0 or hero_fx > 0 or beat_fx > 0
	flick = maxf(0, flick - dt * 2.6)
	beat_fx = maxf(0, beat_fx - dt * 2.1)
	hero_fx = maxf(0, hero_fx - dt)
	message_time = maxf(0, message_time - dt)
	if motion_left > 0 or flick > 0:
		Motion.update(self, dt)
		motion_left = maxf(0, motion_left - dt)
	if not app.prefs.reduced or gig.mode == "online" or notice or motion_left > 0:
		stand.queue_redraw()

extends "res://ui/panel.gd"

const Card = preload("res://ui/card.gd")
const Dealer = preload("res://core/dealer.gd")
const Formation = preload("res://ui/formation.gd")
const Meter = preload("res://ui/scoreboard.gd")
const Lights = preload("res://ui/spotlights.gd")
const Cheers = preload("res://ui/cheers.gd")
const Pointer = preload("res://ui/pointer.gd")
const Stand = preload("res://ui/stand.gd")
const skill_box := Formation.SKILL
const last_box := Formation.LAST
const back_box := Formation.BACKS
const pile_box := Formation.DRAW
var gig
var state := {}
var stage := []
var hand := []
var offers := []
var pieces := {}
var tossed := []
var meter
var lights
var effects
var pointer
var stand
var pulse := 0.0
var time := 0.0
var flick := 0.0
var source := -1
var focused := -1
var banner := ""
var banner_time := 0.0
var message := ""
var message_time := 0.0
var message_pos := Vector2.ZERO
var account := []
var hero_fx := 0.0
var climax := false
var temp_card
var ghost
var old_pos := {}
var temporary := []
var transport := []
var peek_card
var reveal := false
var animated := true


func build() -> void:
	gig = app.gig
	pointer = Pointer.new(self)
	lights = Lights.new()
	_layer(lights, -2)
	meter = Meter.new()
	_layer(meter, 30)
	effects = Cheers.new()
	_layer(effects, 55)
	stand = Stand.new()
	_layer(stand, 41)
	mouse_filter = MOUSE_FILTER_PASS
	header()


func _layer(node, level: int) -> void:
	add_child(node)
	node.z_index = level
	node.setup(self)


func header() -> void:
	for k in ["pause_menu", "skip", "mute"]:
		_remove(k)
	var clip: bool = gig.mode == "spotlight"
	circle("pause_menu", Vector2(63, 61), "back" if clip else "menu", "back" if clip else "pause")
	if gig.mode == "lesson":
		btn("skip", Rect2(1316, 32, 165, 56), db.say("skip"), "ticket", PAPER, "", 27, -1)
	circle(
		"mute", Vector2(1534, 61), "silent" if app.profile.muted else "vol", "unmute" if app.profile.muted else "mute"
	)
	for k in ["pause_menu", "skip", "mute"]:
		if actions.has(k):
			actions[k].z_index = 90


func _remove(k: String) -> void:
	if not actions.has(k):
		return
	_destroy(actions[k])
	actions.erase(k)


func _destroy(c) -> void:
	if is_instance_valid(c) and c.get_parent() == self:
		remove_child(c)
		c.queue_free()


func controls() -> void:
	if gig.spectating() and not gig.finished and gig.state != "end":
		var current := [gig.mode, gig.taking, gig.paused, gig.speed, db.locale]
		if transport == current:
			return
		transport = current
	else:
		transport = []
	for k in temporary:
		_remove(k)
	temporary = []
	if state.is_empty() or gig.finished or gig.state == "end":
		return
	if gig.spectating():
		var in_clip: bool = gig.mode == "spotlight"
		if not in_clip:
			if not gig.taking:
				btn("take", Formation.ACTION, db.say("take"), "parade", GOLD, "play", 36, -2)
			circle("stepback", Vector2(134, 61), "left", "stepback", 44)
			circle("stepnext", Vector2(252, 61), "right", "stepnext", 44)
		circle("pause", Vector2(193, 61), "play" if gig.paused else "pause", "continue" if gig.paused else "pause", 56)
		_speed()
	elif opening() and playable():
		var s: String = db.say("keep") if tossed.is_empty() else db.say("swap.n", {"n": db.number(tossed.size())})
		btn("keep", Rect2(633, 714, 334, 80), s, "parade", GOLD, "", 40, -1)
	elif not opening() and offers.is_empty():
		if playable() and not (gig.mode == "lesson" and state.turn == 0 and state.played == 0):
			btn("pass", Formation.ACTION, db.say("pass"), "parade", GOLD, "mic", 39, -2)
		if gig.can_undo():
			circle("undo", Vector2(70, 820), "back", "undo", 55)
		if gig.mode != "lesson" and (state.side == 1 or gig.get_speed() > 1.0):
			_speed()
	for k in actions:
		if k in ["pause_menu", "skip", "mute"]:
			continue
		actions[k].z_index = 79
		temporary.append(k)


func _speed() -> void:
	var s := str(gig.get_speed()).trim_suffix(".0") + "×"
	var b = btn("speed", Rect2(1410, 546, 116, 44), s, "ticket", PAPER, "", 27)
	b.tooltip_text = db.say("speed")


func ignore_pointer(flag: bool) -> void:
	for b in actions.values():
		b.mouse_filter = MOUSE_FILTER_IGNORE if flag else MOUSE_FILTER_STOP


func _activate(key: String) -> void:
	match key:
		"pass":
			if actions.has("pass"):
				gig.play(["pass"])
		"keep":
			var keep: Array = tossed.duplicate()
			keep.sort()
			gig.keep(keep)
		_:
			super._activate(key)


func _input(e: InputEvent) -> void:
	if not is_inside_tree() or app.overlay or app.exiting or gig.finished:
		return
	if e is InputEventMouseButton or e is InputEventMouseMotion:
		pointer.event(e)


func key_input(code: Key) -> void:
	if gig.spectating():
		if code == KEY_SPACE:
			app.action("pause")
			return
		if code in [KEY_LEFT, KEY_RIGHT] and gig.mode != "spotlight":
			app.action("stepback" if code == KEY_LEFT else "stepnext")
			return
	match code:
		KEY_Z:
			if gig.can_undo():
				gig.undo()
		KEY_R:
			app.action("speed")
		KEY_ENTER, KEY_SPACE:
			if playable() and offers.is_empty():
				_activate("keep" if opening() else "pass")
		_:
			if not playable():
				return
			if code >= KEY_1 and code <= KEY_9:
				var row: Array = offers if not offers.is_empty() else stage if pointer.selected != -1 else hand
				if code - KEY_1 < row.size():
					pointer.press_card(row[code - KEY_1].uid)
			elif code in [KEY_Q, KEY_W, KEY_E, KEY_T, KEY_Y] and not opening() and offers.is_empty():
				var i: int = [KEY_Q, KEY_W, KEY_E, KEY_T, KEY_Y].find(code)
				if i < stage.size():
					pointer.press_card(stage[i].uid)


func cancel() -> bool:
	return pointer.cancel()


func localize() -> void:
	header()
	controls()
	for c in pieces.values() + offers:
		c.localize()
	if temp_card:
		temp_card.localize()
	meter.queue_redraw()
	stand.queue_redraw()
	queue_redraw()


func playable() -> bool:
	return gig.human() and gig.state == "idle" and not gig.finished and not app.overlay


func opening() -> bool:
	return state.get("opening", false) and not gig.spectating()


func visible_side() -> int:
	return state.side if gig.spectating() else 0


func is_in_hand(uid: int) -> bool:
	return not Dealer.find(state.hands[visible_side()], uid).is_empty()


func _instance(id: String, uid: int, zone: String, w: float):
	var c := Card.new()
	add_child(c)
	c.setup(db, id, zone, w)
	c.uid = uid
	return c


func _clear_temp() -> void:
	_destroy(temp_card)
	temp_card = null
	_destroy(ghost)
	ghost = null


func _clear_offer() -> void:
	for c in offers:
		_destroy(c)
	offers = []
	reveal = false


func reset(snapshot: Dictionary) -> void:
	_clear_temp()
	_clear_offer()
	tossed.clear()
	for c in pieces.values():
		_destroy(c)
	pieces = {}
	hand = []
	stage = []
	old_pos.clear()
	pointer.clear()
	message_time = 0.0
	banner_time = 0.0
	state = snapshot
	meter.reset(snapshot)
	effects.reset()
	effects.confetti.clear()
	hero_fx = 0
	flick = 0
	source = -1
	focused = -1
	account = []
	_sync(true)


func _sync(immediate := false) -> void:
	var old := pieces.duplicate()
	pieces = {}
	stage = []
	hand = []
	var side := visible_side()
	var opened := opening()
	for row in ["stage", "hand"]:
		var data: Array = state.stage if row == "stage" else state.hands[side]
		var n := data.size()
		for i in n:
			var item: Dictionary = data[i]
			var c = old.get(item.uid)
			var width := Formation.stage_width(n) if row == "stage" else Formation.hand_width(n)
			if not c or c.key != item.id or c.zone != row:
				if c:
					_destroy(c)
				c = _instance(item.id, item.uid, row, width)
				var dest := (
					Formation.stage(i, n)
					if row == "stage"
					else Formation.opening(i, n) if opened else Formation.hand(i, n)
				)
				if immediate or app.profile.reduced:
					c.place(dest)
				elif row == "stage":
					c.place(old_pos.get(item.uid, Vector2(800, 511)), -5)
					c.scale = Vector2.ONE * .72
				else:
					c.place(pile_box.get_center(), 23)
					c.scale = Vector2.ONE * .43
			old.erase(item.uid)
			c.visible = not opened or row == "hand"
			c.cost = Dealer.cost(db, state, item, side)
			c.points = Dealer.value(db, item)
			c.queue_redraw()
			pieces[item.uid] = c
			if row == "stage":
				stage.append(c)
			else:
				hand.append(c)
	for c in old.values():
		old_pos[c.uid] = c.center()
		_destroy(c)
	_pose(0, immediate)


func _pose(dt: float, immediate := false) -> void:
	var t := 1.0 if immediate or app.profile.reduced or gig.paused else 1 - exp(-dt * 22.0)
	var pick: bool = playable() and offers.is_empty()
	var hold: int = pointer.held
	var selected: int = pointer.selected if pointer.selected != -1 else hold
	var hover: int = pointer.hot if pointer.moved else -1
	var targeting: bool = selected != -1 and not pointer.choices.has(0)
	var opened := opening()
	var slot: int = pointer.gap
	var lifted: int = pointer.pushed
	var final_size := mini(stage.size() + 1, db.rules.stage_size)
	var idx := 0
	for row in [stage, hand]:
		var n: int = row.size()
		for i in n:
			var c = row[i]
			var scene: bool = c.zone == "stage"
			var over: bool = hover == c.uid and (selected == -1 or targeting and scene)
			var active: bool = c.uid == selected
			var bob: bool = c.uid == focused and flick > 0.0
			var drag: bool = pointer.dragging and c.uid == hold and not scene
			var dest: Vector2
			var angle := 0.0
			var w := 0.0
			if scene:
				dest = Formation.stage(i, n)
				w = Formation.stage_width(n)
				if slot >= 0:
					if c.uid == lifted:
						dest = Vector2(185, 135)
						w = 91
						angle = -16
					else:
						dest = Formation.stage(idx + int(idx >= slot), final_size)
						w = Formation.stage_width(final_size)
						idx += 1
				if over or active:
					dest.y -= 9
					w += 7
				if bob and not app.profile.reduced:
					var f := sin(flick * PI)
					dest.y -= 12 * f
					angle = f * (-2.2 if i % 2 else 2.2)
					w += 14 * f
			elif opened:
				dest = Formation.opening(i, n)
				w = 244.0 if n < 5 else 232.0
				if over:
					dest.y -= 10
			else:
				dest = Formation.hand(i, n)
				w = Formation.hand_width(n)
				angle = Formation.fan(i, n)
				if active or over and offers.is_empty():
					dest.y = 663.0 if not active else 642.0
					w = 245.0 if not active else 223.0
					angle = 0
				if drag:
					dest = (pointer.pos + Vector2(0, 91)).clamp(Vector2(115, 165), Vector2(1485, 751))
					w = 178
					angle = -3 if dest.x < 800 else 3
					if slot >= 0:
						dest = Formation.stage(slot, final_size) + Vector2(0, 12)
						angle = -2
						w = Formation.stage_width(final_size) - 10
			c.z_index = (
				68 if opened and not scene else 34 if active or drag else 20 if over else 4 + i if scene else 10 + i
			)
			var s := 1.0 - exp(-dt * 50.0) if drag and not immediate and not app.profile.reduced else t
			c.position = c.position.lerp(dest - c.pivot_offset, s)
			c.scale = c.scale.lerp(Vector2.ONE * w / Card.W, s)
			c.rotation_degrees = lerpf(c.rotation_degrees, angle, s)
			var valid: bool = targeting and scene and c.uid in pointer.choices
			var allowed: bool = opened or c.cost <= state.beats or not pick
			c.status(c.cost, c.points, allowed, active or valid and over or bob)
			var tint := Color.WHITE
			if targeting and not valid and not active:
				tint = Color("#ada0ac")
			if c.uid == lifted:
				tint = Color("#ffa999dc")
			if gig.spectating() and reveal:
				tint = Color("#ada0ba")
			if not scene and not gig.spectating() and state.side == 1 and not opened:
				tint = Color("#b2a9ba")
			c.modulate = c.modulate.lerp(tint, t)
	for i in offers.size():
		var c = offers[i]
		var over: bool = hover == c.uid and playable()
		var dest := Formation.offer(i, offers.size())
		if over:
			dest.y -= 14
		c.position = c.position.lerp(dest - c.pivot_offset, t)
		c.status(c.cost, c.points, true, over)


func ready_action() -> void:
	source = -1
	focused = -1
	hero_fx = 0
	pointer.clear()
	_clear_offer()
	if not gig.show.table.offers.is_empty() and (gig.human() or gig.spectating()):
		var request: Dictionary = gig.show.table.offers[0]
		reveal = request.get("kind") == "talent"
		for i in request.ids.size():
			var c = _instance(request.ids[i], -10 - i, "choice", 263)
			c.cost = maxi(0, c.cost - request.less)
			c.z_index = 67
			c.place(Formation.offer(i, request.ids.size()))
			offers.append(c)
		app.sound.fx("reveal", -3)
	controls()
	stand.queue_redraw()
	queue_redraw()


func choose_card(uid: int) -> void:
	if opening():
		var idx := hand.find(pieces[uid])
		if idx < 0:
			return
		if idx in tossed:
			tossed.erase(idx)
		else:
			tossed.append(idx)
		pieces[uid].mark = idx in tossed
		pieces[uid].queue_redraw()
		app.sound.fx("flip", -3)
		controls()
	elif not offers.is_empty():
		var i := -uid - 10
		if i >= 0 and i < offers.size():
			gig.play(["pick", offers[i].key])


func reject(uid: int, reason: String) -> void:
	message = reason
	message_pos = where(uid) + Vector2(0, -129)
	message_pos.x = clampf(message_pos.x, 170, 1430)
	message_pos.y = clampf(message_pos.y, 146, 592)
	message_time = .82
	app.sound.fx("miss", -8)


func where(uid: int) -> Vector2:
	if uid == 0:
		return skill_box.get_center() if state.side == 0 else meter.face(1) + Vector2(27, 106)
	if pieces.has(uid):
		return pieces[uid].center()
	if temp_card and temp_card.uid == uid:
		return temp_card.center()
	return old_pos.get(uid, Vector2(800, 432))


func begin_move(m: Array) -> void:
	pointer.clear()
	for c in pieces.values():
		old_pos[c.uid] = c.center()
	_clear_offer()
	message_time = 0.0
	for k in temporary:
		if not k in ["speed", "pause", "take", "stepback", "stepnext"]:
			actions[k].visible = false
	if m[0] == "pass":
		app.sound.fx("swipe", -3)
	if m[0] == "open":
		for c in hand:
			c.mark = false
			c.queue_redraw()
		tossed = []
		app.sound.fx("slap", -2)
	if m[0] == "pick":
		app.sound.fx("flip")


func settle(snapshot: Dictionary) -> void:
	state = snapshot
	_clear_temp()
	_sync()
	if state.turn != meter.turn:
		meter.reset(state)
	if effects.flashes.is_empty() and meter.scores != state.hearts:
		meter.land(state.hearts)
	queue_redraw()


func _display_card(e: Dictionary, from: Vector2, to: Vector2) -> void:
	_destroy(temp_card)
	temp_card = _instance(e.card.id, e.card.uid, "show", 180 if to == Formation.RECORD else 206)
	temp_card.points = Dealer.value(db, e.card)
	temp_card.cost = e.get("paid", db.cards[e.card.id].cost)
	temp_card.z_index = 36
	temp_card.place(to)
	old_pos[e.card.uid] = to
	if app.profile.reduced or gig.paused:
		return
	temp_card.place(from, -7)
	temp_card.modulate.a = .5
	var tw: Tween = temp_card.create_tween().set_parallel()
	(
		tw
		. tween_property(temp_card, "position", to - temp_card.pivot_offset, .17 / gig.get_speed())
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_OUT)
	)
	tw.tween_property(temp_card, "rotation", .0, .17 / gig.get_speed())
	tw.tween_property(temp_card, "modulate:a", 1, .09 / gig.get_speed())


func perform(e: Dictionary) -> float:
	var tempo: Dictionary = db.tempo
	var who: int = e.side
	var tint: Color = meter.colors[who]
	var id: String = e.card.get("id", "")
	var uid: int = e.card.get("uid", -2)
	var pos := where(uid)
	var before := state
	state = e.view
	if e.kind != "score" and e.kind != "coin":
		if e.kind in ["change", "open"]:
			meter.reset(state)
		_sync()
	var hold := .0
	match e.kind:
		"open":
			app.sound.fx("deal", -1)
			hold = tempo.start
			banner = (
				db.say("your_turn")
				if state.side == 0 and not gig.spectating()
				else db.say("band_act", {"a": db.say(state.leads[who])})
			)
			banner_time = .63
			stand.queue_redraw()
		"reopen":
			app.sound.fx("deal", -1)
			hold = tempo.start
		"play", "spin":
			source = uid
			var is_record: bool = not db.cards[id].has("value")
			var seen: bool = gig.spectating() or who == 0
			if not seen:
				pos = back_box.get_center()
			var target := Formation.RECORD if is_record or not seen else Vector2(800, 488)
			if e.kind == "spin":
				pos = Vector2(801, 385)
			hold = tempo.spin if e.kind == "spin" else tempo.present if not seen or is_record else tempo.play
			_display_card(e, pos, target)
			if e.target > 0:
				effects.note(target, where(e.target), tint, .12)
			if not is_record:
				old_pos[uid] = target
			app.sound.fx("slap", 0, 1.08 if e.kind == "spin" else 1.0)
			if is_record:
				app.sound.fx(db.cards[id].sound, -2)
				lights.hit(target.x, Color(db.cards[id].accent))
				effects.burst(target, Color(db.cards[id].accent))
		"swap":
			app.sound.fx("swipe", 0, 1.17)
			hold = tempo.swap
		"talent":
			banner = db.say("solo.chosen", {"name": db.say(state.leads[who]), "song": db.say("skill." + id)})
			banner_time = 1.4
			app.sound.fx("claps", -3)
			effects.burst(where(0), GOLD)
			hold = tempo.skill + .25
		"skill":
			source = 0
			hero_fx = .68
			account = [id, who]
			app.sound.fx(db.skills[id].sound)
			if e.target > 0:
				effects.note(where(0), where(e.target), tint)
			lights.hit(pos.x, tint)
			hold = tempo.skill if who == 0 else tempo.present
		"enter", "encore":
			if temp_card and temp_card.uid == uid:
				_clear_temp()
			var slot: int = state.stage.find(e.card)
			var dest := Formation.stage(maxi(0, slot), state.stage.size())
			var color := Color(db.cards[id].accent)
			if e.kind == "encore" and source >= 0 and uid != source:
				effects.note(where(source), dest, tint)
			app.sound.fx(db.cards[id].sound, 0, 1.0 if e.kind == "enter" else 1.09)
			effects.burst(dest + Vector2(20, -52), color)
			lights.hit(dest.x, color)
			focused = uid
			flick = 1
			hold = tempo.enter if e.kind == "enter" else tempo.encore
		"exit", "bounce":
			_destroy(ghost)
			ghost = _instance(id, uid, "stage", Formation.stage_width(before.stage.size()))
			ghost.place(pos)
			ghost.z_index = 32
			ghost.points = Dealer.value(db, e.card)
			if not app.profile.reduced:
				var to := (
					pos + Vector2(0, -98)
					if e.kind == "exit"
					else Vector2(800, 710) if who == visible_side() else back_box.get_center()
				)
				var tw: Tween = ghost.create_tween().set_parallel()
				tw.tween_property(ghost, "position", to - ghost.pivot_offset, tempo.exit / gig.get_speed())
				tw.tween_property(ghost, "scale", Vector2.ONE * .53, tempo.exit / gig.get_speed())
				tw.tween_property(ghost, "modulate:a", .0, tempo.exit / gig.get_speed())
			else:
				ghost.visible = false
			app.sound.fx("flip", -4, .93)
			hold = tempo.exit
		"score":
			if uid != focused and pieces.has(uid):
				focused = uid
				flick = 1
				lights.hit(pos.x, Color(db.cards[id].accent))
			var p: Vector2 = pos + Vector2(67 if pos.x < 1450 else -60, -79)
			p.y = clampf(p.y, 158, 700)
			effects.add_hearts(p, e.n, state.hearts.duplicate(), who, e.steal)
			if e.n >= 4:
				effects.burst(p, tint)
			hold = tempo.score if e.n >= 3 else tempo.score * .75
		"beat", "discount":
			effects.note(pos, Formation.BEATS if e.kind == "beat" else Vector2(785, 672), GOLD)
			app.sound.fx("beat", -2, 1.21)
			hold = tempo.beat + .08
		"boost":
			if who == visible_side() or (not e.targets.is_empty() and pieces.has(e.targets[0])):
				for item in e.targets:
					effects.note(pos, where(item) + Vector2(62, 34), PINK, .16)
			else:
				effects.note(pos, back_box.get_center(), tint, .16)
			app.sound.fx("beat", -3, 1.08)
			hold = tempo.beat + .1
		"coin":
			var at := pos + Vector2(0, 10)
			at.y = clampf(at.y, 226, 700)
			var delta: float = effects.coin(at, e, [])
			hold = delta + .03 if e.get("hold", false) else tempo.heads
		"change":
			_clear_temp()
			banner = (
				db.say("your_turn")
				if who == 0 and not gig.spectating()
				else db.say("band_act", {"a": db.say(state.leads[who])})
			)
			banner_time = .69
			app.sound.fx("beat", -2, 1.25 if who == 0 else .92)
			hold = tempo.change
		"draw":
			app.sound.fx("deal", -4, .96)
			hold = tempo.deal * .70
		"full":
			if who == visible_side():
				reject(0, db.say("fullhand"))
			hold = .22
	stand.queue_redraw()
	queue_redraw()
	return hold


func coin_landed(hit: bool, _invited: Array) -> void:
	if not hit:
		meter.react(1 - state.side, .61)


func celebrate() -> void:
	lights.flash = 1.0
	lights.flash_color = meter.colors[state.side]
	effects.burst(Vector2(379, 471), GOLD, true)
	effects.burst(Vector2(1221, 471), meter.colors[state.side], true)
	app.sound.fx("crowd", -3)


func _inspect() -> void:
	var should_peek: bool = (
		pointer.area == "last"
		and pointer.dwell >= db.tempo.peek
		and state.last != ""
		and not pointer.dragging
		and not temp_card
	)
	if not should_peek:
		_destroy(peek_card)
		peek_card = null
	elif not peek_card:
		peek_card = _instance(state.last, -100, "show", 252)
		peek_card.z_index = 63
		peek_card.place(Vector2(166, 292))
	stand.queue_redraw()


func inspect() -> void:
	pointer.dwell += get_process_delta_time()
	_inspect()
	_pose(.025, true)


func step(dt: float) -> void:
	time += dt if not app.profile.reduced else 0
	pulse = 0.0 if app.profile.reduced else app.sound.beat()
	meter.tick(dt)
	effects.tick(dt)
	lights.tick(dt)
	pointer.dwell += dt / gig.get_speed()
	flick = maxf(0, flick - dt * 2.6)
	hero_fx = maxf(0, hero_fx - dt)
	banner_time = maxf(0, banner_time - dt)
	message_time = maxf(0, message_time - dt)
	_pose(dt)
	_inspect()
	queue_redraw()

extends RefCounted

const Skill := 0
const None := -1
var v
var pos := Vector2(-500, -500)
var down := Vector2.ZERO
var held := None
var hot := None
var selected := None
var choices := []
var dragging := false
var dwell := 0.0
var area := ""
var moved := false
var gap := -1
var pushed := -1


func _init(board) -> void:
	v = board


func clear() -> void:
	held = None
	hot = None
	selected = None
	choices = []
	gap = -1
	pushed = -1
	dragging = false
	dwell = 0.0
	area = ""
	moved = false
	v.ignore_pointer(false)


func cancel() -> bool:
	if selected != None or held != None:
		clear()
		return true
	return false


func _find(p: Vector2) -> int:
	if not v.cards.offers.is_empty():
		for c in v.cards.offers:
			if c.contains(p):
				return c.uid
		return None
	if v.opening():
		for c in v.cards.hand:
			if c.contains(p):
				return c.uid
		return None
	if v.Formation.SKILL.has_point(p):
		return Skill
	for c in v.cards.stage:
		if c.contains(p):
			return c.uid
	if not dragging:
		for i in v.cards.hand.size():
			if v.Formation.in_hand(p, i, v.cards.hand.size()):
				return v.cards.hand[i].uid
		for j in range(v.cards.hand.size() - 1, -1, -1):
			var c = v.cards.hand[j]
			if c.contains(p):
				return c.uid
	return None


func _can_inspect() -> bool:
	return (
		not v.gig.spectating()
		and not v.opening()
		and v.cards.offers.is_empty()
		and v.state.remaining[0] > 0
		and v.gig.state in ["idle", "think", "peer"]
		and selected == None
		and held == None
	)


func _hint(p: Vector2) -> String:
	if not v.cards.offers.is_empty() or v.opening():
		return ""
	if p.distance_to(v.meter.face(0)) < 55:
		return "hero0"
	if p.distance_to(v.meter.face(1)) < 55:
		return "hero1"
	if v.Formation.SKILL.has_point(p):
		return "skill"
	if v.Formation.BACKS.has_point(p):
		return "enemy"
	if v.Formation.DRAW.has_point(p) and _can_inspect():
		return "pile"
	return ""


func _space(p: Vector2) -> void:
	gap = -1
	pushed = -1
	if not dragging or not choices.has(0) or not v.cards.is_in_hand(held):
		return
	if not v.Formation.DROP.has_point(p) or v.cards.pieces[held].record:
		return
	pushed = v.state.pushed
	var n: int = v.state.slots
	var best := INF
	for i in n:
		var dx := absf(v.Formation.stage(i, n).x - p.x)
		if dx < best:
			gap = i
			best = dx


func hover(p: Vector2) -> void:
	pos = p
	_space(p)
	var next := _find(p)
	var zone := _hint(p)
	if next != hot or area != zone:
		dwell = 0
		if (next != None or zone != "") and held == None:
			v.app.sound.fx("tick", -9, 1.09)
	area = zone
	hot = next
	moved = true
	var actionable: bool = (hot != None and v.playable()) or zone == "pile"
	v.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if actionable else Control.CURSOR_ARROW


func event(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		if not dragging and held != None and not v.opening() and v.cards.offers.is_empty() and e.position.distance_to(down) > v.db.tempo.drag_threshold:
			dragging = true
			v.ignore_pointer(true)
		hover(e.position)
		return
	if not e is InputEventMouseButton:
		return
	if e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
		cancel()
		return
	if e.button_index != MOUSE_BUTTON_LEFT:
		return
	if e.pressed and v.Formation.DRAW.has_point(e.position) and _can_inspect():
		clear()
		v.get_viewport().set_input_as_handled()
		v.app.sound.fx("flip", -3)
		v.app.navigate.emit("deck")
		return
	if not v.playable():
		return
	if e.pressed:
		hover(e.position)
		down = e.position
		if selected != None:
			if choices.has(hot):
				var card := selected
				var target := hot
				clear()
				v.gig.play(card, target)
				v.get_viewport().set_input_as_handled()
				return
			clear()
			v.get_viewport().set_input_as_handled()
			return
		if hot == None:
			return
		held = hot
		v.get_viewport().set_input_as_handled()
		if not v.opening() and v.cards.offers.is_empty():
			if not _prepare(held):
				return
			v.app.sound.fx("flip", -6, 1.12)
		return
	if held == None:
		return
	v.get_viewport().set_input_as_handled()
	_space(e.position)
	var uid := held
	held = None
	var was_drag := dragging
	dragging = false
	v.ignore_pointer(false)
	var dest: int = uid if not was_drag and e.position.distance_to(down) <= v.db.tempo.drag_threshold else _find(e.position)
	if v.opening() or not v.cards.offers.is_empty():
		if dest == uid:
			v.choose_card(uid)
		return
	if choices.has(0):
		var from_hand: bool = v.cards.is_in_hand(uid)
		var over_stage: bool = v.Formation.DROP.has_point(e.position)
		var over_call: bool = not from_hand and v.Formation.CALL.has_point(e.position)
		if (not was_drag and dest == uid) or (was_drag and (over_stage or over_call)):
			v.gig.play(uid, 0, gap)
		clear()
	elif was_drag:
		if choices.has(dest):
			v.gig.play(uid, dest)
		clear()
	elif dest == uid:
		selected = uid
	else:
		clear()


func _prepare(uid: int) -> bool:
	var info: Dictionary = v.state.hints[uid]
	if info.message.is_empty():
		choices = info.targets
		return true
	v.reject(uid, v.db.say(info.message, {"n": v.db.number(info.missing)}))
	clear()
	return false


func press_card(uid: int) -> void:
	if selected != None:
		if uid in choices:
			v.gig.play(selected, uid)
		clear()
	elif v.opening() or not v.cards.offers.is_empty():
		v.choose_card(uid)
	elif _prepare(uid):
		if choices.has(0):
			clear()
			v.gig.play(uid, 0)
		else:
			selected = uid

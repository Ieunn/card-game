extends RefCounted

const Dealer = preload("res://core/dealer.gd")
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
	choices.clear()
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
	if v.offers.size() > 0:
		for c in v.offers:
			if c.contains(p):
				return c.uid
		return None
	if v.opening():
		for c in v.hand:
			if c.contains(p):
				return c.uid
		return None
	if v.skill_box.has_point(p):
		return Skill
	for c in v.stage:
		if c.contains(p):
			return c.uid
	if not dragging:
		for i in v.hand.size():
			if v.Formation.in_hand(p, i, v.hand.size()):
				return v.hand[i].uid
		for j in range(v.hand.size() - 1, -1, -1):
			var c = v.hand[j]
			if c.contains(p):
				return c.uid
	return None


func _can_inspect() -> bool:
	return (
		not v.gig.spectating()
		and not v.opening()
		and v.offers.is_empty()
		and v.state.remaining[0] > 0
		and v.gig.state in ["idle", "think", "peer"]
		and selected == None
		and held == None
	)


func _hint(p: Vector2) -> String:
	if v.offers.size() > 0 or v.opening():
		return ""
	if p.distance_to(v.meter.face(0)) < 55:
		return "hero0"
	if p.distance_to(v.meter.face(1)) < 55:
		return "hero1"
	if v.skill_box.has_point(p):
		return "skill"
	if v.last_box.has_point(p) and v.state.last != "":
		return "last"
	if v.back_box.has_point(p):
		return "enemy"
	if v.pile_box.has_point(p) and _can_inspect():
		return "pile"
	return ""


func _space(p: Vector2) -> void:
	gap = -1
	pushed = -1
	if not dragging or not choices.has(0) or not v.is_in_hand(held):
		return
	if not Rect2(222, 133, 1156, 410).has_point(p) or not v.db.cards[v.pieces[held].key].has("value"):
		return
	var row: Array = v.state.stage
	var prior := Dealer.Stage.before_entry(row, v.db.rules.stage_size)
	if prior.size() != row.size():
		pushed = Dealer.Stage.oldest(row).uid
	var n := prior.size() + 1
	var best := 10000.0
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
	v.queue_redraw()


func event(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		if held != None and not v.opening() and v.offers.is_empty() and e.position.distance_to(down) > 11:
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
	if e.pressed and v.pile_box.has_point(e.position) and _can_inspect():
		clear()
		v.get_viewport().set_input_as_handled()
		v.app.sound.fx("flip", -3)
		v.app.modal("deck")
		return
	if not v.playable():
		return
	if e.pressed:
		hover(e.position)
		down = e.position
		if selected != None:
			if choices.has(hot):
				var request := ["play", selected, hot]
				clear()
				v.gig.play(request)
				v.get_viewport().set_input_as_handled()
				return
			clear()
			v.get_viewport().set_input_as_handled()
			return
		if hot == None:
			return
		held = hot
		v.get_viewport().set_input_as_handled()
		if not v.opening() and v.offers.is_empty():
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
	var dest: int = uid if not was_drag and e.position.distance_to(down) < 12 else _find(e.position)
	if v.opening() or not v.offers.is_empty():
		if dest == uid:
			v.choose_card(uid)
		return
	if choices.has(0):
		var from_hand: bool = v.is_in_hand(uid)
		var surface := Rect2(222, 133, 1156, 410)
		if (
			not was_drag and dest == uid
			or (
				was_drag
				and (
					surface.has_point(e.position)
					or (
						not from_hand
						and e.position.y >= 133
						and e.position.y <= 619
						and e.position.x > 190
						and e.position.x < 1410
					)
				)
			)
		):
			var request := ["play", uid, 0]
			if gap >= 0:
				request.append(gap)
			v.gig.play(request)
		clear()
	elif was_drag:
		if choices.has(dest):
			v.gig.play(["play", uid, dest])
		clear()
	elif dest == uid:
		selected = uid
	else:
		clear()


func _prepare(uid: int) -> bool:
	var t: Dictionary = v.state
	var db = v.db
	var c: Dictionary = Dealer.card(t, uid) if uid != 0 else {}
	var amount: int = db.skills[t.skills[t.side]].cost if uid == 0 else Dealer.cost(db, t, c)
	var goal := Dealer.need(db, t, uid)
	choices = Dealer.options(t, goal)
	var note := ""
	if uid == 0 and t.used:
		note = db.say("skill.used")
	elif amount > t.beats:
		note = db.say("need", {"n": db.number(amount - t.beats)})
	elif choices.is_empty():
		var messages := {
			"stage": "stage_empty",
			"stage_any": "stage_empty",
			"pair": "need_pair",
			"history": "unavailable",
			"opposing": "their_score",
			"played": "first_card",
			"fullhand": "fullhand",
			"past": "no.past",
			"ends": "need_pair"
		}
		note = db.say(messages.get(goal, "stage_empty"))
	if note != "":
		v.reject(uid, note)
		clear()
		return false
	return true


func press_card(uid: int) -> void:
	if selected != None:
		if uid in choices:
			v.gig.play(["play", selected, uid])
		clear()
	elif v.opening() or not v.offers.is_empty():
		v.choose_card(uid)
	elif _prepare(uid):
		if choices.has(0):
			clear()
			v.gig.play(["play", uid, 0])
		else:
			selected = uid

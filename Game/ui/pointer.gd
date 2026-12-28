extends RefCounted

var desk
var gig
var selected := -1
var anchor := -1
var stage_hot := -1
var hand_hot := -1
var held := -1
var previous := -1
var down := Vector2.ZERO
var at := Vector2.ZERO
var dragging := false
var route := []


func _init(board) -> void:
	desk = board
	gig = desk.gig


func clear() -> void:
	selected = -1
	held = -1
	previous = -1
	anchor = -1
	dragging = false
	stage_hot = -1
	hand_hot = -1
	route.clear()


func cancel() -> bool:
	if selected != -1 or held != -1 or anchor != -1:
		clear()
		return true
	return false


func idle() -> bool:
	return gig.state=="idle" and gig.human() and not desk.app.overlay


func hover(c, on:bool) -> void:
	if not idle() and not desk.can_pick(c):
		return
	if c.role=="hand":
		if on: hand_hot = c.index
		elif hand_hot == c.index: hand_hot = -1
	elif c.role == "stage" and not dragging:
		if on: stage_hot = c.index
		elif stage_hot == c.index: stage_hot = -1
	if on and not dragging:
		desk.app.sound.fx("tick",-6,1.0+c.index*.08)


func tap(c, point:Vector2) -> void:
	if desk.app.overlay: return
	if gig.state == "ask":
		if desk.can_pick(c):
			gig.choose(c.key)
		return
	if not idle():
		return
	if c.role=="hand":
		if anchor != -1:
			gig.play_card(c.index,anchor)
		else:
			previous = selected
			selected = c.index
			held = c.index
			down = point
			at = point
			desk.app.sound.fx("flip",0,1.03)
	elif c.role == "stage":
		if selected != -1:
			gig.play_card(selected,c.index)
		else:
			anchor = -1 if anchor == c.index else c.index
			desk.app.sound.fx("flip")


func _over_stage(pos:Vector2) -> int:
	for c in desk.stage:
		if Rect2(-8,-8,c.size.x+16,c.size.y+16).has_point(c.get_global_transform().affine_inverse()*pos):
			return c.index
	return -1


func _over_hand(pos:Vector2) -> bool:
	for c in desk.hand:
		if Rect2(Vector2.ZERO,c.size).has_point(c.get_global_transform().affine_inverse()*pos):
			return true
	return false


func event(e:InputEvent) -> void:
	if not idle(): return
	if e is InputEventMouseMotion and held >= 0:
		at = e.position
		if down.distance_to(at)>11:
			dragging = true
		if dragging:
			var spot := _over_stage(at)
			if spot>=0 and spot!=stage_hot:
				desk.app.sound.fx("flip",-6,1.14+spot*.13)
			stage_hot = spot
	if not e is InputEventMouseButton:
		return
	if e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
		cancel()
	elif e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			if not _over_hand(e.position) and _over_stage(e.position)<0:
				clear()
			return
		if held >= 0:
			var idx := held
			held = -1
			if dragging:
				dragging = false
				var target := _over_stage(e.position)
				if target >= 0:
					gig.play_card(idx,target)
				else:
					clear()
			elif previous == selected:
				selected = -1


func key_input(code:Key) -> void:
	if code < KEY_1 or code > KEY_9:
		return
	var i:int = code-KEY_1
	var show = desk.show
	if gig.state == "ask":
		var choices:Array = show.song.prompt.options
		if desk.offers:
			if i < choices.size() and not desk.offers.looking:
				gig.choose(choices[i])
		else:
			var group:Array = desk.hand if show.song.prompt.kind=="hand" else desk.stage
			if i < group.size() and choices.has(group[i].key):
				gig.choose(group[i].key)
		return
	if not idle(): return
	if selected>=0:
		if i < desk.stage.size():
			gig.play_card(selected,i)
	elif i<desk.hand.size():
		if anchor>=0: gig.play_card(i,anchor)
		else: selected=i

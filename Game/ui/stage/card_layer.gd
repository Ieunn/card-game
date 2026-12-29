extends Control

const Card = preload("res://ui/shared/card.gd")
const Formation = preload("res://ui/stage/formation.gd")
var db
var stage := []
var hand := []
var offers := []
var pieces := {}
var temp_card: Card
var ghost: Card
var old_pos := {}
var reveal := false


func _init(catalog) -> void:
	db = catalog
	mouse_filter = MOUSE_FILTER_IGNORE


func _destroy(c) -> void:
	if c:
		remove_child(c)
		c.queue_free()


func localize() -> void:
	for c in pieces.values() + offers:
		c.localize()
	if temp_card:
		temp_card.localize()


func where(uid: int) -> Vector2:
	if pieces.has(uid):
		return pieces[uid].center()
	if temp_card and temp_card.uid == uid:
		return temp_card.center()
	return old_pos.get(uid, Vector2(800, 432))


func begin_move() -> void:
	old_pos.clear()
	for c in pieces.values():
		old_pos[c.uid] = c.center()
	clear_offer()


func reset() -> void:
	clear_temp()
	clear_offer()
	for c in pieces.values():
		_destroy(c)
	pieces = {}
	hand = []
	stage = []
	old_pos.clear()


func is_in_hand(uid: int) -> bool:
	return pieces.has(uid) and pieces[uid].zone == "hand"


func _instance(id: String, uid: int, zone: String, w: float) -> Card:
	var c := Card.new()
	add_child(c)
	c.setup(db, id, zone, w)
	c.uid = uid
	return c


func clear_temp(fade := false, speed := 1.0) -> void:
	if fade and temp_card and temp_card.record:
		var sleeve = temp_card
		var out: Tween = sleeve.create_tween().set_parallel()
		var duration: float = .16 / speed
		out.tween_property(sleeve, "modulate:a", .0, duration)
		out.tween_property(sleeve, "position:y", sleeve.position.y - 41, duration)
		out.tween_property(sleeve, "rotation", -.19, duration)
		out.tween_property(sleeve, "scale", sleeve.scale * .76, duration)
		out.chain().tween_callback(sleeve.queue_free)
	else:
		_destroy(temp_card)
	temp_card = null
	_destroy(ghost)
	ghost = null


func clear_offer() -> void:
	for c in offers:
		_destroy(c)
	offers = []
	reveal = false


func show_offer(request: Dictionary) -> void:
	reveal = request.talent
	for i in request.ids.size():
		var c = _instance(request.ids[i], -10 - i, "choice", 263)
		c.cost = request.prices[i]
		c.z_index = 67
		c.place(Formation.offer(i, request.ids.size()))
		offers.append(c)


func sync(state: Dictionary, opened: bool, immediate: bool) -> void:
	var old := pieces
	pieces = {}
	stage = []
	hand = []
	for row in ["stage", "hand"]:
		var data: Array = state.stage if row == "stage" else state.hand
		var n := data.size()
		if n == 0:
			continue
		var width := Formation.stage_width(n) if row == "stage" else Formation.hand_width(n)
		for i in n:
			var item: Dictionary = data[i]
			var c = old.get(item.uid)
			if not c or c.key != item.id or c.zone != row:
				if c:
					_destroy(c)
				c = _instance(item.id, item.uid, row, width)
				var dest := (
					Formation.stage(i, n)
					if row == "stage"
					else Formation.opening(i, n) if opened else Formation.hand(i, n)
				)
				if immediate:
					c.place(dest)
				elif row == "stage":
					c.place(old_pos.get(item.uid, Vector2(800, 511)), -5)
					c.scale = Vector2.ONE * .72
				else:
					c.place(Formation.DRAW.get_center(), 23)
					c.scale = Vector2.ONE * .43
			old.erase(item.uid)
			c.visible = not opened or row == "hand"
			if c.cost != item.cost or c.points != item.value:
				c.cost = item.cost
				c.points = item.value
				c.queue_redraw()
			pieces[item.uid] = c
			if row == "stage":
				stage.append(c)
			else:
				hand.append(c)
	for c in old.values():
		old_pos[c.uid] = c.center()
		_destroy(c)


func show_play(e: Dictionary, from: Vector2, to: Vector2, reduced: bool, speed: float) -> void:
	_destroy(temp_card)
	temp_card = _instance(e.card.id, e.card.uid, "show", 180 if to == Formation.RECORD else 206)
	temp_card.points = e.card.value
	temp_card.cost = e.get("paid", db.cards[e.card.id].cost)
	temp_card.z_index = 36
	temp_card.place(to)
	old_pos[e.card.uid] = to
	if reduced:
		return
	temp_card.place(from, -7)
	temp_card.modulate.a = .5
	var tw: Tween = temp_card.create_tween().set_parallel()
	(
		tw
		. tween_property(temp_card, "position", to - temp_card.pivot_offset, .17 / speed)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_OUT)
	)
	tw.tween_property(temp_card, "rotation", .0, .17 / speed)
	tw.tween_property(temp_card, "modulate:a", 1, .09 / speed)


func show_exit(card: Dictionary, count: int, from: Vector2, to: Vector2, duration: float) -> void:
	_destroy(ghost)
	ghost = null
	if duration == 0:
		return
	ghost = _instance(card.id, card.uid, "stage", Formation.stage_width(count))
	ghost.place(from)
	ghost.z_index = 32
	ghost.points = card.value
	var tw := ghost.create_tween().set_parallel()
	tw.tween_property(ghost, "position", to - ghost.pivot_offset, duration)
	tw.tween_property(ghost, "scale", Vector2.ONE * .53, duration)
	tw.tween_property(ghost, "modulate:a", .0, duration)

extends "res://ui/ink.gd"

const Card = preload("res://ui/card.gd")
var desk
var remembered := []
var tracked_side := 1
var focus := ""
var timer := 0.0
var shown
var inspected := ""
var guest_spot := Vector2(1437,622)
var pointer := Vector2(-1,-1)


func setup(board) -> void:
	desk = board
	size = FULL.size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func reset() -> void:
	end_cue()
	remembered.clear()
	tracked_side = 1-desk.show.table.side if desk.gig.spectating() else 1
	remembered.append_array(desk.show.table.known[tracked_side])
	inspected = ""
	_forget()
	queue_redraw()


func localize() -> void:
	if shown: shown.localize()


func _spot(i: int) -> Vector2:
	return _seat(tracked_side,i)


static func _seat(side: int, i: int) -> Vector2:
	return Vector2(1310+i*49 if side else 290-i*49,123)


func destination(song) -> Vector2:
	var owned: Array = song.after.known[song.side]
	return _seat(song.side,maxi(0,owned.find(song.prize)))


func _forget() -> void:
	if shown:
		remove_child(shown)
		shown.queue_free()
		shown = null


func _show(id: String, at: Vector2, angle: float, width: float, tint:Color) -> void:
	_forget()
	shown = Card.new()
	add_child(shown)
	shown.setup(desk.db,id,"hand",-1,width)
	shown.savings(desk.show.table.bank.get(id,0))
	shown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shown.highlight(true,false,false,false,false,tint)
	shown.place(at,angle)


func cue(id: String, duration: float) -> Vector2:
	focus = id
	timer = duration
	var c = desk._find_actor(id)
	if c:
		return c.center()
	if desk.gig.spectating() or desk.show.table.side==0:
		for card in desk.hand:
			if card.key==id:
				return card.center()
	_show(id,guest_spot,4.0,198,desk._tone())
	if not desk.app.profile.reduced:
		shown.place(guest_spot+Vector2(115,45),8.0)
		shown.modulate.a = .3
	var i := remembered.find(id)
	if i>=0: desk.effects.note(_spot(i),guest_spot,desk._tone())
	return guest_spot


func end_cue() -> void:
	if not focus.is_empty():
		focus = ""
		_forget()
		queue_redraw()
	timer = 0


func _input(event:InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		pointer = event.position


func tick(dt: float) -> void:
	if not focus.is_empty():
		timer -= dt
		if timer<=0:
			end_cue()
		elif shown:
			var t := 1.0 if desk.app.profile.reduced else 1-exp(-dt*26)
			shown.modulate.a = lerpf(shown.modulate.a,1.0,t)
			shown.position = shown.position.lerp(guest_spot-shown.pivot_offset,t)
			shown.rotation_degrees = lerpf(shown.rotation_degrees,-2.0,t)
		return
	inspect()


func inspect() -> void:
	if not focus.is_empty(): return
	var id := ""
	var paused: bool = desk.gig.spectating() and desk.gig.paused and not desk.offers
	if paused or (desk.pointer.idle() and desk.pointer.held<0):
		var p := pointer
		for i in remembered.size():
			if p.distance_squared_to(_spot(i))<24.0*24.0:
				id = remembered[i]
				break
	if inspected==id: return
	inspected = id
	_forget()
	if id!="":
		var lower:bool = desk.stage.size()>=5 or desk.lead!=null
		var at := Vector2(1481 if tracked_side else 119,623 if lower else 324)
		_show(id,at,0,202,desk.meter.colors[tracked_side])
	queue_redraw()


func _draw() -> void:
	for i in remembered.size():
		var id: String = remembered[i]
		var active := id==inspected or id==focus
		var p := _spot(i)
		var tint: Color = GOLD if active else (desk.meter.colors[tracked_side] if desk.db.supports.has(id) else FAINT)
		draw_circle(p+Vector2(0,1),25,DARK,true,-1,true)
		portrait(desk.db.cards[id].art,p,23 if active else 20,tint)

extends "res://ui/ink.gd"

const Card = preload("res://ui/card.gd")
const Action = preload("res://ui/action.gd")

var desk
var offer:Dictionary
var can_pick := false
var cards := []
var eye
var looking := false
var selected := ""
var hover := ""


func setup(board, request:Dictionary, act:bool) -> void:
	desk = board
	offer = request
	size = FULL.size
	can_pick = act
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 60
	var n:int = offer.options.size()
	for i in n:
		var c := Card.new()
		add_child(c)
		c.setup(desk.db,offer.options[i],"offer",i,296 if n<=3 else 257)
		c.place(Vector2(800+(i-(n-1)*.5)*minf(345,1420.0/n),460), (i-(n-1)*.5)*3.0)
		c.partner = desk.show.table.stage[desk.show.song.seat]
		c.localize()
		cards.append(c)
		if can_pick:
			c.tapped.connect(_pick)
			c.entered.connect(_hover)
		else:
			c.mouse_filter = MOUSE_FILTER_IGNORE
	if can_pick:
		eye = Action.new()
		add_child(eye)
		eye.setup(Rect2(691,722,218,64),desk.db.say("see"),"ticket",PAPER,"watch",30)
		eye.activated.connect(peek)
	if not desk.app.profile.reduced:
		modulate.a = 0
		create_tween().tween_property(self,"modulate:a",1.0,.10)


func peek() -> void:
	looking = not looking
	for c in cards:
		c.visible = not looking
	if eye:
		eye.title = desk.db.say("back" if looking else "see")
		eye.icon = "back" if looking else "watch"
		eye.position = Vector2(1280,730) if looking else Vector2(691,722)
		eye.queue_redraw()
	queue_redraw()


func _hover(c, val:bool) -> void:
	if val:
		desk.app.sound.fx("tick",-4,1.15)
		hover = c.key
	elif hover == c.key:
		hover = ""
	_refresh()


func _pick(c,_pos) -> void:
	if can_pick:
		desk.gig.choose(c.key)


func _refresh() -> void:
	for c in cards:
		var bright:bool = c.key == selected or c.key == hover
		c.highlight(bright,false,selected!="" and not bright,false,false,GOLD)
		c.position.y = 460-c.pivot_offset.y-(18 if bright else 0)
	queue_redraw()


func mark(id:String) -> void:
	selected = id
	_refresh()


func localize() -> void:
	for c in cards:
		c.localize()
	if eye:
		eye.title = desk.db.say("back" if looking else "see")
		eye.queue_redraw()
	queue_redraw()


func _gui_input(e:InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		accept_event()
		if can_pick and (looking or e.button_index == MOUSE_BUTTON_RIGHT):
			peek()


func _draw() -> void:
	if looking: return
	draw_rect(FULL, Color("#110920cf"))
	var line: String = desk.db.say("ask."+offer.kind,{"name":desk.db.name_of(offer.source)})
	if not can_pick:
		line = desk.db.say("guest")
	draw_set_transform(Vector2(800,185),-.034)
	var w := maxf(260,FACE.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,54).x+95)
	slash(Rect2(-w*.5+4,-31,w,81),DARK,20)
	slash(Rect2(-w*.5,-40,w,81),GOLD,20,4,DARK)
	line_text(line,Rect2(-w*.5+14,-42,w-28,80),49,DARK)
	sparkle(Vector2(w*.5+27,-13),21,PINK)
	sparkle(Vector2(-w*.5-27,14),18,MINT)
	draw_set_transform(Vector2.ZERO)

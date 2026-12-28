extends "res://ui/ink.gd"

signal tapped(card, point)
signal entered(card, state)

const LiveCaption = preload("res://ui/live_caption.gd")
const W = 246.0
const H = 312.0
var key := ""
var db
var accent: Color
var role := ""
var index := 0
var hot := false
var lit := false
var sung := false
var selected := false
var primary := false
var ready_light := false
var tone := GOLD
var _title := ""
var _act := ""
var _texture: Texture2D
var _rare := false
var partner := ""
var _stage := []
var _seat := -1
var amount := -1


func setup(catalog, id: String, zone: String, slot: int, w:float=246.0) -> void:
	db = catalog
	key = id
	role = zone
	index = slot
	var data: Dictionary = db.cards[key]
	accent = Color(data.accent)
	_title = db.name_of(key)
	_act = db.line(key)
	_texture = art(data.art)
	_rare = data.pool != "house"
	size = Vector2(W,H)
	pivot_offset = size*.5
	scale = Vector2.ONE * w/W
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(_over.bind(true))
	mouse_exited.connect(_over.bind(false))
	accessibility_name = _title + "  " + _act
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	queue_redraw()


func singing(stage: Array, slot: int, with_singer: String) -> void:
	_stage = stage
	_seat = slot
	partner = with_singer
	localize()


func savings(saved: int) -> void:
	if amount == saved: return
	amount = saved
	localize()


func localize() -> void:
	_title = db.name_of(key)
	_act = LiveCaption.for_stage(db,key,_stage,_seat,partner)
	if amount>0 and db.savers.has(key):
		_act = db.saved_line(key,amount,partner!="")
	accessibility_name = _title + "  " + _act
	queue_redraw()


func place(c: Vector2, degrees: float = 0.0) -> void:
	position = c - pivot_offset
	rotation_degrees = degrees


func center() -> Vector2:
	return position + pivot_offset


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		tapped.emit(self, get_global_mouse_position())


func _over(value:bool) -> void:
	hot = value
	entered.emit(self,value)


func highlight(glow: bool, pick: bool, used: bool, light: bool, lead: bool, color: Color) -> void:
	if lit == glow and selected == pick and sung == used and ready_light == light and primary == lead and tone == color:
		return
	lit = glow
	selected = pick
	sung = used
	ready_light = light
	primary = lead
	tone = color
	queue_redraw()


func _draw() -> void:
	var onstage := role == "stage"
	var border := GOLD if _rare else PAPER
	var active := selected or lit
	if active: border = tone
	var card := Rect2(Vector2.ZERO,size)
	round_box(Rect2(3,10,W,H), Color("#100a20bb"),19)
	if active:
		round_box(card.grow(11),Color(tone,.20),25)
		round_box(card.grow(6),tone,22)
	elif ready_light:
		round_box(card.grow(4),Color(tone,.94),21)
	round_box(Rect2(0,5,W,H),DARK,16,3,BLACK)
	round_box(card,border,16,4,DARK)
	var photo := Rect2(10,10,W-20,196 if onstage else 200)
	round_box(photo.grow(2.8),DARK,6)
	var region := Rect2(0,0,_texture.get_width(),photo.size.y*_texture.get_width()/photo.size.x)
	region.position.y = (_texture.get_height()-region.size.y)*.29
	draw_texture_rect_region(_texture,photo,region)
	if _rare:
		polygon([8,7,67,7,8,66],DARK)
		sparkle(Vector2(26,26),15,GOLD,.48,.00,5)
	var text_panel := Rect2(8,204,W-16,H-212)
	if not onstage:
		text_panel.position.y += 3
		text_panel.size.y -= 3
	round_box(text_panel, Color("#fff3bc") if _rare else PAPER,8)
	if onstage:
		# The name and ability travel together when a poster changes seats.
		slash(Rect2(29,183,188,48),DARK,12.0)
		sparkle(Vector2(52,206),6.5,accent)
		sparkle(Vector2(W-52,206),6.5,accent)
		line_text(_title,Rect2(59,182,W-118,48),33,PAPER)
	else:
		slash(Rect2(24,181,198,49),DARK,11.0,3.0,DARK)
		slash(Rect2(29,184,188,43),accent,11.0)
		line_text(_title,Rect2(41,181,W-82,48),34,DARK)
	paragraph(_act,Rect2(13,232,W-26,65),24 if db.locale=="zh_CN" else 21,DARK,2 if db.locale=="zh_CN" else 3,1)
	if primary:
		draw_circle(Vector2(W-9,10),25,DARK,true,-1,true)
		draw_circle(Vector2(W-9,10),21,tone,true,-1,true)
		sparkle(Vector2(W-9,10),14,DARK,.49,.15,5)
	if sung:
		round_box(card,Color("#130b285a"),16)
		draw_circle(Vector2(W*.5,H-4),15,DARK,true,-1,true)
		heart(Vector2(W*.5,H-4),18,tone)

extends "res://ui/ink.gd"

const W := 246.0
const H := 326.0
var key := ""
var uid := -1
var zone := ""
var db
var accent := GOLD
var ready_now := true
var highlighted := false
var mark := false
var switching := false
var cost := 0
var points := 0
var qty := 0
var text := ""
var title := ""
var poster: Texture2D
var base_price := 0
var record := false


func setup(catalog,id:String,where:String,width:float=246.0) -> void:
	db = catalog
	zone = where
	key = id
	base_price = db.cards[key].cost
	points = db.cards[key].get("value",0)
	cost = base_price
	accent = Color(db.cards[key].accent)
	record = not db.cards[key].has("value")
	poster = art(db.cards[key].art)
	size = Vector2(W,H)
	pivot_offset = size*.5
	scale = Vector2.ONE * width/W
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	localize()


func localize() -> void:
	title = db.name_of(key)
	text = db.line(key)
	accessibility_name = title+"  "+text
	queue_redraw()


func place(c:Vector2,angle:=0.0) -> void:
	position=c-pivot_offset
	rotation_degrees=angle


func center() -> Vector2:
	return position+pivot_offset


func contains(p:Vector2) -> bool:
	return visible and Rect2(Vector2.ZERO,size).has_point(get_transform().affine_inverse()*p)


func status(price:int,value:int,available:bool,active:bool) -> void:
	if ready_now!=available or highlighted!=active or cost!=price or points!=value:
		cost=price
		points=value
		ready_now=available
		highlighted=active
		queue_redraw()


func _draw() -> void:
	var on_stage := zone=="stage"
	var r := Rect2(Vector2.ZERO,size)
	var edge := PAPER if not record else MINT
	if highlighted:
		round_box(r.grow(11),Color(GOLD,.26),25)
		round_box(r.grow(6),GOLD,22)
	round_box(Rect2(2,9,W,H),Color("#0d071ed5"),19,3,BLACK)
	round_box(Rect2(0,4,W,H),DARK,17,3,BLACK)
	round_box(r,edge,16,4,DARK)
	var photo := Rect2(10,10,W-20,197)
	round_box(photo.grow(2.8),DARK,7)
	if record:
		round_box(photo,accent.darkened(.13),5)
		var center_disc := Vector2(W*.5,110)
		disc(center_disc,97,-.28,accent)
		portrait(db.cards[key].art,center_disc,80,PAPER)
	else:
		var region := Rect2(0,0,poster.get_width(),photo.size.y*poster.get_width()/photo.size.x)
		region.position.y = (poster.get_height()-region.size.y)*.28
		draw_texture_rect_region(poster,photo,region)
	round_box(Rect2(8,207,W-16,H-215),PAPER,8)
	var label := DARK if on_stage or record else accent
	var cx := 123.0 if record else 106.0
	var w := 200.0 if record else 172.0
	slash(Rect2(cx-w*.5,182,w,48),DARK,12,4,DARK)
	slash(Rect2(cx-w*.5+1,183,w-2,45),label,12)
	line_text(title,Rect2(cx-w*.5+11,180,w-22,50),33,MINT if record else PAPER if on_stage else DARK)
	if not record:
		var value_spot := Vector2(213,205)
		heart_badge(value_spot,points,points>db.cards[key].value)
	var shade := GOLD if ready_now else Color("#c7babc")
	if ready_now and cost<base_price: shade=MINT
	beat_badge(Vector2(23,24),cost,shade)
	paragraph(text,Rect2(11,237,W-22,71),24 if db.locale=="zh_CN" else 22,DARK,2 if db.locale=="zh_CN" else 3,1)
	if qty>0 or switching:
		var center_qty := Vector2(W-17,19)
		draw_circle(center_qty,24,BLACK,true,-1,true)
		draw_circle(center_qty,20,MINT if qty==db.rules.copies else GOLD,true,-1,true)
		if switching: pict("swap",center_qty,14,DARK)
		else: line_text(str(qty),Rect2(center_qty-Vector2(19,21),Vector2(38,41)),30,DARK,NUM)
	if mark:
		round_box(r,Color("#10071e99"),15)
		draw_circle(Vector2(W/2,H/2),46,DARK,true,-1,true)
		pict("swap",Vector2(W/2,H/2),32,GOLD)

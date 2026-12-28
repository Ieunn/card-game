extends "res://ui/panel.gd"

const Card = preload("res://ui/card.gd")
var chosen:=0
var draft:Dictionary
var editing:=false
var is_new:=false
var dirty:=false
var name_box:LineEdit
var page:=0
var kind:="all"
var price:=-1
var catalog:=[]
var items:=[]
var art_cards:=[]
var previews:=[]
var list:=[]
var album_page:=0
var incoming:=""
var grab:=""
var press_at:=Vector2.ZERO
var crossed:=false
var pointer:=Vector2.ZERO
var exchange_flash:=""
var exchange_time:=.0
var clock:=0.0
var safe_title:=""
var flash:=0.0
var max_price:=0
var current_name:String:
	get: return name_box.text.strip_edges() if is_instance_valid(name_box) else db.title(draft)


func build() -> void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for id in db.cards: max_price=maxi(max_price,db.cards[id].cost)
	select(app.profile.selected)


func select(i:int) -> void:
	chosen=i
	draft=app.profile.bands[i].duplicate(true)
	is_new=false
	editing=false
	dirty=false
	incoming=""
	album_page=int(i/6.0)
	refresh()


func _clear() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	actions.clear()
	art_cards.clear()
	items.clear()
	previews.clear()
	grab=""
	crossed=false
	name_box=null


func refresh() -> void:
	var heading:=current_name
	_clear()
	circle("back",Vector2(63,62),"back","back",58)
	if editing:
		_build_filter()
		_cards()
	else:
		_albums()
	_sidebar(heading)
	queue_redraw()


func _invisible(key:String,r:Rect2,label:String):
	var b=btn(key,r,"","label",DARK)
	b.accessibility_name=label
	b.entered.connect(queue_redraw)
	b.mouse_exited.connect(queue_redraw)
	return b


func _albums() -> void:
	var count:int=app.profile.bands.size()
	for i in range(6*album_page,mini(count,6*album_page+6)):
		var b:Dictionary=app.profile.bands[i]
		var c:=album_center(i%6)
		_invisible("album:"+str(i),Rect2(c-Vector2(160,142),Vector2(321,285)),db.title(b))
	var total:=ceili(count/6.0)
	if total>1:
		circle("older",Vector2(410,822),"left","prev",51)
		circle("newer",Vector2(706,822),"right","next",51)
	if count<db.rules.set_limit:
		btn("create",Rect2(77,789,231,65),db.say("create"),"ticket",PAPER,"new",30,-1.5)
		btn("copy",Rect2(824,790,229,62),db.say("copy"),"tag",DARK,"collection",28)
	if not draft.has("preset"):
		btn("erase.set",Rect2(876,35,166,56),db.say("erase"),"tag",DARK,"",25)


func _build_filter() -> void:
	for i in 3:
		var k:String=["all","singer","record"][i]
		btn("filter:"+k,Rect2(132+i*130,37,119,52),db.say(k),"ticket",GOLD if kind==k else PAPER,"",26)
	var prices:=[]
	for id in db.pools[kind]:
		var amount:int=db.cards[id].cost
		if not prices.has(amount): prices.append(amount)
	prices.sort()
	var gap:=minf(67,461.0/maxi(1,prices.size()-1))
	for i in prices.size():
		var j:int=prices[i]
		var cx:=597+i*gap
		var b=_invisible("cost:"+str(j),Rect2(cx-25,37,51,52),str(j))
		b.accessibility_name=db.say("price",{"n":j})
	catalog.clear()
	for id in db.pools[kind]:
		if price<0 or db.cards[id].cost==price: catalog.append(id)
	catalog.sort_custom(db.by_cost)
	if page*8>=catalog.size(): page=0
	if catalog.size()>8:
		circle("prev",Vector2(407,822),"left","prev",51)
		circle("next",Vector2(704,822),"right","next",51)
	btn("empty",Rect2(71,794,178,57),db.say("clear"),"tag",DARK,"",27)
	if draft.has("preset"):
		btn("reset",Rect2(876,794,177,57),db.say("reset"),"tag",DARK,"",27)


func _cards() -> void:
	for i in range(page*8,mini(catalog.size(),(page+1)*8)):
		var c:=Card.new()
		add_child(c)
		c.setup(db,catalog[i],"shelf",220)
		var p:=Vector2(180+(i%4)*253,291+floori((i%8)/4.0)*324)
		c.place(p)
		c.qty=draft.cards.count(c.key)
		art_cards.append(c)
		items.append(p)
		var b=_invisible("add:"+c.key,Rect2(p-Vector2(112,147),Vector2(224,294)),c.title+" "+c.text)
		b.gui_input.connect(_card_input.bind(c.key))


func _card_input(e:InputEvent,id:String) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		if incoming!="":
			incoming=""
		else: command("remove",id)
	elif e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		if draft.cards.count(id)<db.rules.copies:
			grab=id
			press_at=pointer


func _sidebar(heading:String) -> void:
	if editing:
		name_box=LineEdit.new()
		name_box.text=heading
		name_box.placeholder_text=db.say("name")
		name_box.max_length=20
		name_box.position=Vector2(1150,37)
		name_box.size=Vector2(282,57)
		name_box.add_theme_font_override("font",FACE)
		name_box.add_theme_font_size_override("font_size",31)
		for k in ["normal","focus","read_only"]: name_box.add_theme_stylebox_override(k,StyleBoxEmpty.new())
		name_box.add_theme_color_override("font_color",PAPER)
		name_box.add_theme_color_override("caret_color",GOLD)
		name_box.add_theme_color_override("selection_color",PINK)
		name_box.text_changed.connect(_rename)
		name_box.text_submitted.connect(func(_value): name_box.release_focus())
		add_child(name_box)
	_invisible("pick_lead",Rect2(1136,112,403,100),db.say("pick"))
	_list()
	var ready:bool=draft.cards.size()==db.rules.deck_size
	if editing:
		var title:String=db.say("save" if ready else "cardcount",{"n":db.rules.deck_size-draft.cards.size()})
		var b=btn("save",Rect2(1164,770,350,69),title,"parade",GOLD if ready else FAINT,"check" if ready else "",35,-1.4)
		b.locked=not ready
	else:
		btn("edit",Rect2(1137,776,127,63),db.say("edit"),"ticket",PAPER,"",30,-1)
		btn("use",Rect2(1274,767,263,77),db.say("use"),"parade",GOLD,"play",34,-1)


func _list() -> void:
	list.clear()
	for id in draft.cards:
		if not list.has(id): list.append(id)
	list.sort_custom(db.by_cost)
	for i in list.size():
		var id:String=list[i]
		var r:=row(i)
		var b=_invisible("remove:"+id,r,db.name_of(id))
		if not editing: b.mouse_default_cursor_shape=Control.CURSOR_ARROW
		var v:=Card.new()
		add_child(v)
		v.setup(db,id,"view",266)
		v.place(Vector2(962,clampf(r.get_center().y,215,677)))
		v.z_index=90
		v.visible=false
		previews.append(v)


func _rename(_text:String) -> void:
	dirty=true
	queue_redraw()


func row(i:int) -> Rect2:
	var h:=minf(49.0,512.0/maxi(1,list.size()))
	return Rect2(1138,227+i*h,400,h-2)


func album_center(i:int) -> Vector2:
	var count:=mini(6,app.profile.bands.size()-album_page*6)
	var line:=floori(i/3.0)
	var across:=mini(3,count-line*3)
	return Vector2(568+((i%3)-(across-1)*.5)*347,443 if count<4 else 282+line*319)


func from_recording(band:Dictionary) -> void:
	var i:int=app.profile.match_band(band)
	if i>=0:
		select(i)
		_start_edit(false,false)
	elif app.profile.bands.size()<db.rules.set_limit:
		draft=band
		_start_edit(true,false)


func _start_edit(new:bool,empty:bool) -> void:
	is_new=new
	editing=true
	dirty=false
	kind="all"
	price=-1
	page=0
	if new:
		if empty:
			draft={"lead":draft.lead,"cards":[],"name":db.say("userband",{"n":app.profile.bands.size()-db.sets.size()+1})}
		else:
			draft.name=(db.title(draft) if draft.has("remix_of") else db.say("copy.title",{"title":db.title(draft)})).left(20)
			for k in ["preset","rid","remix_of"]: draft.erase(k)
	else:
		draft=app.profile.bands[chosen].duplicate(true)
	safe_title=db.title(draft)
	refresh()


func _store() -> void:
	if not db.valid_set(draft) or draft.cards.size()!=db.rules.deck_size: return
	var label:=current_name
	if label!="" and label!=safe_title: draft.name=label
	draft.edited=true
	if is_new:
		chosen=app.profile.bands.size()
		app.profile.bands.append(draft.duplicate(true))
	else:
		app.profile.bands[chosen]=draft.duplicate(true)
	app.profile.selected=chosen
	app.profile.save()
	app.sound.fx("claps",-6)
	select(chosen)


func _change(id:String,add:bool) -> void:
	if not editing: return
	if add and draft.cards.count(id)>=db.rules.copies:
		flash=.32
		app.sound.fx("miss",-8)
		return
	if not add and not draft.cards.has(id): return
	if add and draft.cards.size()>=db.rules.deck_size:
		incoming="" if incoming==id else id
		app.sound.fx("flip",-4)
		return
	if add:
		draft.cards.append(id)
		exchange_flash=id
	elif incoming!="":
		var selected:=incoming
		incoming=""
		if selected==id: return
		draft.cards[draft.cards.find(id)]=selected
		exchange_flash=selected
		app.sound.fx("flip",-7)
	else:
		draft.cards.erase(id)
		exchange_flash=""
	exchange_time=.42
	dirty=true
	app.sound.fx("deal",-3,1.09 if add else .85)
	refresh()


func back() -> void:
	if editing:
		if incoming!="": incoming=""
		elif is_instance_valid(name_box) and name_box.has_focus():
			name_box.release_focus()
		elif dirty: app.modal("discard")
		else: select(chosen)
	else: app.home()


func command(cmd:String,v:String) -> void:
	if cmd not in ["add","remove","back"]: incoming=""
	match cmd:
		"album": select(int(v))
		"back": back()
		"edit","create","copy": _start_edit(cmd!="edit",cmd=="create")
		"save": _store()
		"use":
			app.profile.selected=chosen
			app.profile.save()
			app.home()
		"reset":
			draft=db.starter(draft.preset)
			name_box.text=db.title(draft)
			safe_title=name_box.text
			dirty=true
			refresh()
		"confirm_clear":
			draft.cards=[]
			dirty=true
			refresh()
		"confirm_erase":
			if draft.has("preset"): return
			app.profile.remove_band(chosen)
			select(app.profile.selected)
		"confirm_discard": select(chosen)
		"singer":
			draft.lead=v
			if not editing:
				app.profile.bands[chosen].lead=v
				app.profile.save()
			else: dirty=true
			refresh()
		"add","remove": _change(v,cmd=="add")
		"filter":
			kind=v
			price=-1
			page=0
			refresh()
		"cost":
			price=-1 if price==int(v) else int(v)
			page=0
			refresh()
		"next","prev":
			page=posmod(page+(1 if cmd=="next" else -1),maxi(1,ceili(catalog.size()/8.0)))
			refresh()
		"older","newer":
			album_page=posmod(album_page+(1 if cmd=="newer" else -1),ceili(app.profile.bands.size()/6.0))
			select(album_page*6)
		_: app.action(cmd)


func _activate(k:String) -> void:
	if not k.begins_with("remove:") and not k.begins_with("add:"): app.sound.fx("slap",-2)
	command(k.get_slice(":",0),k.get_slice(":",1))


func _input(e:InputEvent) -> void:
	if app.overlay: return
	if editing and (e is InputEventMouseMotion or e is InputEventMouseButton):
		pointer=e.position
		if grab!="" and e is InputEventMouseMotion and pointer.distance_to(press_at)>17:
			crossed=true
		if grab!="" and e is InputEventMouseButton and not e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
			var from:=grab
			var swap:=crossed
			grab=""
			crossed=false
			if swap:
				var b=actions["add:"+from]
				b.down=false
				b.set_process(true)
				get_viewport().set_input_as_handled()
				incoming=""
				if Rect2(1111,136,455,622).has_point(pointer):
					if draft.cards.size()<db.rules.deck_size:
						_change(from,true)
					else:
						for i in list.size():
							if row(i).grow(1).has_point(pointer):
								incoming=from
								_change(list[i],false)
								break
				return
	if e is InputEventMouseButton and e.pressed and e.position.x<1115:
		if e.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
			var next:bool=e.button_index==MOUSE_BUTTON_WHEEL_DOWN
			var k:=("next" if next else "prev") if editing else ("newer" if next else "older")
			if actions.has(k):
				get_viewport().set_input_as_handled()
				command(k,"")


func _process(delta:float) -> void:
	if app.overlay:
		for c in previews: c.visible=false
		return
	if not app.profile.reduced: clock+=delta
	flash=maxf(0,flash-delta)
	exchange_time=maxf(0,exchange_time-delta)
	for i in art_cards.size():
		var c=art_cards[i]
		var over:bool=actions["add:"+c.key].over
		var t:=1.0 if app.profile.reduced else 1-exp(-delta*22)
		var source:bool=grab==c.key and crossed
		var selected:bool=incoming==c.key
		var aim:Vector2=pointer-Vector2(106,15) if source else items[i]-Vector2(0,10 if selected else 7 if over else 0)
		c.position=c.position.lerp(aim-c.pivot_offset,t if not source else 1.0)
		c.scale=c.scale.lerp(Vector2.ONE*(.59 if source else 220.0/Card.W),t)
		c.z_index=95 if source else 3 if over or selected else 0
		if c.switching!=selected:
			c.switching=selected
			c.queue_redraw()
		c.status(c.cost,c.points,true,selected or over)
		c.modulate=Color.WHITE if over or c.qty<db.rules.copies else Color(.73,.70,.80)
	var preview_x:=962 if incoming=="" or catalog.find(incoming)%4!=3 else 693
	for i in previews.size():
		previews[i].visible=actions["remove:"+list[i]].over and not crossed
		if previews[i].visible:
			previews[i].place(Vector2(preview_x,clampf(row(i).get_center().y,215,677)))
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(art("stage"),FULL,false)
	draw_rect(FULL,Color("#130920c4"))
	if editing: _draw_filter()
	else:
		line_text(db.say("my_sets"),Rect2(126,16,465,93),56,PAPER,FACE,HORIZONTAL_ALIGNMENT_LEFT)
		for i in range(6*album_page,mini((album_page+1)*6,app.profile.bands.size())):
			_draw_album(i)
		if app.profile.bands.size()>6:
			line_text(str(album_page+1)+" / "+str(ceili(app.profile.bands.size()/6.0)),Rect2(447,787,220,69),37,PAPER,NUM)
	_draw_list()


func _draw_filter() -> void:
	for k in max_price+1:
		var cmd:="cost:"+str(k)
		if not actions.has(cmd): continue
		var at:Vector2=actions[cmd].position+actions[cmd].pivot_offset
		if price==k: draw_circle(at,30,MINT,true,-1,true)
		beat_badge(at,k,GOLD if price in [-1,k] or actions[cmd].over else FAINT,22)
	if catalog.size()>8:
		line_text(str(page+1)+" / "+str(ceili(catalog.size()/8.0)),Rect2(446,788,220,67),37,PAPER,NUM)
	elif catalog.is_empty():
		disc(Vector2(548,435),107,clock*.5,FAINT)


func _draw_album(index:int) -> void:
	var b:Dictionary=app.profile.bands[index]
	var cover:String=b.get("cover",b.cards[0])
	var tone:=Color(db.cards[cover].accent)
	var pos:=album_center(index%6)
	var over:bool=actions["album:"+str(index)].over
	var angle:=deg_to_rad([ -2.6,1.8,-2,1.5,-1.8,1.3][index%6])
	var selected:=index==chosen
	var edge:=GOLD if selected else MINT if over else PAPER
	draw_set_transform(pos-Vector2(0,7 if over else 0),angle)
	disc(Vector2(45,1),116,clock*(1.25 if selected else .31),tone)
	var jacket:=Rect2(-146,-126,246,246)
	round_box(Rect2(jacket.position+Vector2(5,10),jacket.size),BLACK,6)
	round_box(jacket.grow(5 if selected else 2),edge,5)
	draw_texture_rect(art(db.cards[cover].art),jacket.grow(-5),false)
	slash(Rect2(-165,65,296,66),DARK,14,3,edge)
	line_text(db.title(b),Rect2(-89,64,198,65),35,edge)
	portrait(db.rules.leads[b.lead].portrait,Vector2(-127,90),34,edge)
	if selected:
		draw_circle(Vector2(99,-114),24,DARK,true,-1,true)
		draw_circle(Vector2(99,-114),20,GOLD,true,-1,true)
		pict("check",Vector2(99,-114),16,DARK)
	draw_set_transform(Vector2.ZERO)


func _draw_list() -> void:
	var role:Dictionary=db.rules.leads[draft.lead]
	var edge:=GOLD if actions.pick_lead.over else PAPER
	round_box(Rect2(1111,26,455,852),BLACK,28,3,DARK)
	round_box(Rect2(1111,20,455,852),Color("#261335"),28,3,Color("#82506d"))
	if not editing:
		line_text(db.title(draft),Rect2(1142,33,280,67),37,PAPER,FACE,HORIZONTAL_ALIGNMENT_LEFT)
	else:
		draw_line(Vector2(1149,93),Vector2(1424,93),Color("#aa7193"),2)
		pict("edit",Vector2(1403,70),14,FAINT)
	line_text(str(draft.cards.size())+" / "+str(db.rules.deck_size),Rect2(1438,35,95,63),38,PINK if flash>0 else MINT if draft.cards.size()==db.rules.deck_size else FAINT,NUM)
	round_box(Rect2(1136,112,403,100),Color("#150b24"),17,2,edge if actions.pick_lead.over else Color("#542e56"))
	portrait(role.portrait,Vector2(1188,161),38,edge)
	beat_badge(Vector2(1217,190),role.cost,GOLD,16)
	line_text(db.say(draft.lead),Rect2(1246,112,167,43),29,edge,FACE,HORIZONTAL_ALIGNMENT_LEFT)
	pict("swap",Vector2(1513,135),13,edge)
	paragraph(db.line(draft.lead),Rect2(1241,152,282,52),19,FAINT,2,0)
	for i in list.size():
		var k:String=list[i]
		var p:=row(i)
		var active:bool=row(i).grow(1).has_point(pointer) if crossed else actions["remove:"+k].over
		var swapping:bool=(incoming!="" or crossed) and draft.cards.size()==db.rules.deck_size
		if exchange_time>0 and k==exchange_flash: round_box(p.grow(2.5),Color(MINT,clampf(exchange_time*5,0,1)),8)
		card_row(db,k,p,active_color(active,i),active,draft.cards.count(k),editing,swapping)


func active_color(over:bool,i:int) -> Color:
	if over: return MINT if incoming!="" or crossed else GOLD
	return Color("#45234d") if i%2==0 else Color("#361d42")

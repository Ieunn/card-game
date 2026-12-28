extends "res://ui/panel.gd"

const Card = preload("res://ui/card.gd")
const Formation = preload("res://ui/formation.gd")
const Score = preload("res://ui/scoreboard.gd")
const Lights = preload("res://ui/spotlights.gd")
const Cheers = preload("res://ui/cheers.gd")
const Pointer = preload("res://ui/pointer.gd")
const Preview = preload("res://ui/preview.gd")
const Invitation = preload("res://ui/invitation.gd")

var gig
var show
var stage := []
var hand := []
var meter
var lights
var effects
var pointer
var offers
var offer_data := {}
var can_answer := false
var pulse := .0
var lead
var cameo
var playing
var vocals := []
var offstage := []
var lit_choice := ""
var bounce := 0.0
var ending := false
var drop_offer := false
var ui_keys := []
var hit_chorus := false
var reserved := []
var returning := ""


func build() -> void:
	gig = app.gig
	show = gig.show
	pointer = Pointer.new(self)
	lights = Lights.new()
	add_child(lights)
	lights.z_index = -2
	lights.setup(self)
	meter = Score.new()
	add_child(meter)
	meter.setup(self)
	effects = Cheers.new()
	add_child(effects)
	effects.z_index = 45
	effects.setup(self)
	_header()


func _header() -> void:
	circle("pause_menu",Vector2(65,63),"menu","pause")
	circle("guide",Vector2(1455,63),"guide","guide")
	circle("mute",Vector2(1536,63),"silent" if app.profile.muted else "vol","unmute" if app.profile.muted else "mute")
	for k in ["pause_menu","guide","mute"]:
		actions[k].z_index = 80


func _remove_action(k: String) -> void:
	if actions.has(k):
		remove_child(actions[k])
		actions[k].queue_free()
		actions.erase(k)


func controls() -> void:
	for k in ui_keys:
		_remove_action(k)
	ui_keys.clear()
	if gig.spectating():
		btn("take",Rect2(1333,778,220,70),db.say("take"),"parade",GOLD,"play",36,-2.0)
		circle("stepback",Vector2(65,815),"left","stepback",54)
		circle("stepnext",Vector2(223,815),"right","stepnext",54)
		var icon := "play" if gig.paused else "pause"
		circle("pause",Vector2(144,815),icon,"continue" if gig.paused else "pause",71)
		btn("speed",Rect2(82,713,123,46),str(gig.get_speed()).trim_suffix(".0")+"×","ticket",PAPER,"",27)
		ui_keys = ["take","stepback","stepnext","pause","speed"]
	else:
		if gig.can_undo():
			circle("undo",Vector2(86,815),"back","undo",60)
			ui_keys.append("undo")
		if show.table.side == 1 or gig.get_speed()>1.0:
			btn("speed",Rect2(1410,792,119,50),str(gig.get_speed()).trim_suffix(".0")+"×","ticket",PAPER,"",28)
			ui_keys.append("speed")
	for k in ui_keys:
		actions[k].z_index = 80
		if k=="speed": actions[k].tooltip_text = db.say("speed")
	queue_redraw()


func freeze_buttons() -> void:
	for k in ui_keys:
		if actions.has(k):
			actions[k].visible = false


func plan(index:int, slot:int) -> void:
	pointer.selected = index
	pointer.stage_hot = slot
	app.sound.fx("flip",-2)


func localize() -> void:
	for k in ["pause_menu","guide","mute"]:
		_remove_action(k)
	_header()
	controls()
	for v in stage + hand:
		v.localize()
	if lead: lead.localize()
	if cameo: cameo.localize()
	if offers: offers.localize()
	meter.queue_redraw()
	queue_redraw()


func reset_input() -> void:
	pointer.clear()


func _free_card(v) -> void:
	if not is_instance_valid(v):
		return
	remove_child(v)
	v.queue_free()


func _card(key: String, zone: String, i:int, w:float):
	var v := Card.new()
	add_child(v)
	v.setup(db,key,zone,i,w)
	v.tapped.connect(pointer.tap)
	v.entered.connect(pointer.hover)
	return v


func deal(initial:bool) -> void:
	hide_offer()
	reset_input()
	vocals.clear()
	hit_chorus = false
	reserved.clear()
	returning = ""
	playing = null
	ending = false
	offstage.clear()
	bounce = 0.0
	lit_choice = ""
	effects.reset()
	if initial:
		meter.lifetime = 0.0
		effects.confetti.clear()
	meter.reset()
	var seats: Array = show.table.stage
	var cards: Array = show.table.hands[show.table.side if gig.spectating() else 0]
	var old := {}
	for c in stage + hand + [lead]:
		if c and c.visible and not initial:
			old[c.key] = [c.center(),c.rotation_degrees,c.scale]
		_free_card(c)
	_free_card(cameo)
	lead = null
	cameo = null
	hand.clear()
	stage.clear()
	for i in seats.size():
		var v = _card(seats[i],"stage",i,249)
		stage.append(v)
		var spot := Formation.stage(i,seats.size())
		v.place(spot)
		v.z_index = 3
		if not app.profile.reduced and not gig.paused:
			if old.has(v.key):
				var data = old[v.key]
				v.place(data[0],data[1])
				v.scale = data[2]
			elif not initial:
				v.place(spot-Vector2(0,94),-5)
				v.scale = Vector2.ONE*.56
				v.modulate.a = .18
	for i in cards.size():
		var v = _card(cards[i],"hand",i,Formation.hand_width(cards.size()))
		hand.append(v)
		var r := Formation.fan(i,cards.size())
		var spot := Formation.hand(i,cards.size())
		v.place(spot,r)
		v.z_index = 10+i
		if not app.profile.reduced and not gig.paused:
			if old.has(v.key):
				v.place(old[v.key][0],old[v.key][1])
			else:
				v.place(spot+Vector2(40,92 if initial else 145),r+8)
	_refresh_motion(1.0 if gig.paused else 0.0)
	if not initial:
		app.sound.fx("deal",0,.97)
	queue_redraw()


func _input(e:InputEvent) -> void:
	if not is_inside_tree() or app.overlay or gig.finished:
		return
	if e is InputEventMouseButton or e is InputEventMouseMotion:
		pointer.event(e)


func key_input(code:Key) -> void:
	match code:
		KEY_SPACE when gig.spectating(): app.action("pause")
		KEY_LEFT when gig.spectating(): app.action("stepback")
		KEY_RIGHT when gig.spectating(): app.action("stepnext")
		KEY_Z when gig.can_undo(): app.action("undo")
		KEY_R: app.action("speed")
		_: pointer.key_input(code)


func cancel() -> bool:
	if offers and can_answer and offers.looking:
		offers.peek()
		return true
	return pointer.cancel()


func can_pick(card) -> bool:
	return can_answer and not offer_data.is_empty() and not offers and offer_data.options.has(card.key) and ((offer_data.kind=="hand" and card.role=="hand") or (offer_data.kind=="join" and card.role=="stage"))


func offer(request:Dictionary, ask:bool) -> void:
	offer_data = request
	can_answer = ask
	reset_input()
	lit_choice = ""
	if request.kind in ["guest","encore"]:
		offers = Invitation.new()
		add_child(offers)
		offers.setup(self,request,ask)
		for b in actions.values():
			move_child(b, -1)
	app.sound.fx("reveal" if ask else "deal",-2 if ask else -3)
	queue_redraw()


func hide_offer() -> void:
	if offers:
		remove_child(offers)
		offers.queue_free()
		offers = null
	drop_offer = false
	offer_data = {}
	can_answer = false
	lit_choice = ""
	reset_input()
	queue_redraw()


func _tone() -> Color:
	return meter.colors[show.table.side]


func _find_actor(id:String):
	for c in [lead,cameo] + stage + hand:
		if c and c.key==id and c.visible:
			return c
	return null


func _stage_pos(c) -> Vector2:
	return Formation.stage(c.index,stage.size(),lead.index if lead else -1,c==lead)


func _pose(c, spot:Vector2, angle:float, w:float, glow:bool, active:bool, spent:bool, ready:bool, tint:Color, dt:float, muted:=false) -> void:
	var t := 1.0 if app.profile.reduced else 1-exp(-dt*21.0)
	c.position = c.position.lerp(spot - c.pivot_offset, t)
	c.rotation_degrees = lerpf(c.rotation_degrees,angle,t)
	c.scale = c.scale.lerp(Vector2.ONE*w/Card.W,t)
	c.highlight(glow,active,spent,ready,c==lead,tint)
	var color := Color("#ccc1ce") if muted else Color.WHITE
	if ending and c!=lead and c.key!=returning and vocals.has(c.key) and not app.profile.reduced:
		color.a = 0.0
	c.modulate = c.modulate.lerp(color,t)


func _preview() -> Array:
	if (not pointer.idle() and not gig.announced) or (pointer.dragging and pointer.stage_hot < 0):
		return []
	var s:int = pointer.anchor if pointer.anchor >= 0 else pointer.stage_hot
	var h:int = pointer.selected if pointer.selected >= 0 else pointer.hand_hot
	if s < 0 or h < 0 or (pointer.anchor < 0 and pointer.selected < 0):
		return []
	return Preview.links(db,show.table.stage,hand[h].key,s,meter.scores[0]-meter.scores[1])


func _refresh_motion(dt:float) -> void:
	var can_act:bool = pointer.idle() or gig.announced
	var preview := _preview()
	var lit := []
	for pair in preview: lit.append(pair[1])
	pointer.route = preview
	var pick := not offer_data.is_empty()
	var col := _tone()
	var cast := stage.duplicate()
	if lead: cast.append(lead)
	for c in cast:
		var i:int = c.index
		var spot := _stage_pos(c)
		var angle := 0.0
		var width := Formation.stage_width(cast.size())
		var active:bool = (c == playing and not ending) or (can_act and (i==pointer.anchor or (pointer.selected>=0 and pointer.stage_hot==i)))
		var ready:bool = (can_act and pointer.selected>=0) or (pick and not offers and offer_data.options.has(c.key))
		var bright:bool = lit.has(i) or lit_choice==c.key or can_pick(c) and pointer.stage_hot == i
		var spent:bool = vocals.has(c.key) and c!=playing and c.key!=returning
		if c.key==returning: bright=true
		if c.key in reserved and not pick: ready=true
		var hovered:bool = can_act and pointer.stage_hot == i
		if active or hovered or bright:
			spot.y -= 14 if active else 6
			width += 10 if active else 4
			if active and playing:
				var lift := 0.0 if app.profile.reduced else sin(PI*bounce)
				spot.y -= lift*11
				angle = lift*(-3.0 if i%2 else 3.0)
				width += 10*lift
		if ending and c.key == returning:
			spot = Vector2(800,670) if gig.spectating() or show.table.side==0 else Vector2(1245,90)
			width = 165
		elif ending and c!=lead and vocals.has(c.key) and not app.profile.reduced:
			spot.y -= 124
			width *= .60
		c.z_index = 20 if active else 3
		c.mouse_filter = MOUSE_FILTER_STOP if pointer.idle() or can_pick(c) else MOUSE_FILTER_IGNORE
		_pose(c,spot,angle,width,bright,active,spent,ready,GOLD if can_act or can_pick(c) else col,dt, pick and not ready)
	for c in hand:
		var i:int = c.index
		var room_for_guest:bool = cameo!=null and offer_data.get("kind")!="hand"
		var spot := Formation.hand(i,hand.size(),room_for_guest)
		var angle := Formation.fan(i,hand.size())
		var width := Formation.hand_width(hand.size(),room_for_guest)
		var active:bool = can_act and pointer.selected==i
		var drag:bool = active and pointer.held==i and pointer.dragging
		var bright:bool = lit_choice == c.key or (pointer.hand_hot==i and (can_act or can_pick(c)))
		var ready:bool = (can_act and pointer.anchor>=0) or (pick and not offers and offer_data.options.has(c.key))
		if active or bright:
			spot.y -= 46 if not active else 55
			angle = 0
			width += 15
		if drag:
			spot = pointer.at+Vector2(0,67)
			if pointer.stage_hot>=0:
				var target := Formation.stage(pointer.stage_hot,stage.size())
				spot = Vector2(target.x,622)
				width = 191
			spot = spot.clamp(Vector2(108,144),Vector2(1492,764))
			angle = -3 if pointer.at.x<800 else 3
		c.z_index = 32 if active or bright else 10+i
		c.visible = not offstage.has(c.key) and not reserved.has(c.key)
		c.mouse_filter = MOUSE_FILTER_STOP if (pointer.idle() or can_pick(c)) and not drag else MOUSE_FILTER_IGNORE
		var dim:bool = (pick and not ready) or (not can_act and not ready and (playing!=null or show.table.side==1 and not gig.spectating()))
		_pose(c,spot,angle,width,bright and ready,active,false,ready,GOLD,dt*1.65 if drag else dt,dim)
	if cameo:
		cameo.z_index = 31
		cameo.mouse_filter = MOUSE_FILTER_IGNORE
		var spot := Vector2(800,656 if not pick else 649)
		var width := 245.0 if not pick else 181.0
		if offer_data.get("kind") == "hand":
			spot = Vector2(146,600)
			width = 172.0
		_pose(cameo,spot,-3,width,false,true,false,false,col,dt)


func step(dt:float) -> void:
	pulse = 0.0 if app.profile.reduced else app.sound.beat()
	bounce = maxf(0.0,bounce-dt*3.3)
	meter.tick(dt)
	lights.tick(dt)
	effects.tick(dt)
	_refresh_motion(dt)
	queue_redraw()


func _bring_on(event:Dictionary) -> void:
	var actor:Dictionary = event.actor
	var from = _find_actor(actor.via)
	var origin:Vector2 = from.center() if from else Vector2(800,532)
	if actor.zone in ["guest","hand"]:
		_free_card(cameo)
		cameo = _card(actor.id,"cameo",-1,180)
		cameo.singing(show.table.stage,actor.slot,show.song.lead if actor.zone=="hand" else show.table.stage[show.song.seat])
		cameo.place(Vector2(800,805),11)
		if actor.zone=="hand":
			var pos:int = show.table.hands[show.table.side].find(actor.id)
			if pos>=0 and (gig.spectating() or show.table.side==0):
				cameo.place(hand[pos].center(),0)
			offstage.append(actor.id)
		playing = cameo
	else:
		_free_card(cameo)
		cameo = null
		playing = lead if actor.zone=="lead" else stage[actor.slot]
		if actor.zone=="stage":
			playing.singing(show.table.stage,actor.slot,show.song.lead)
	reserved.erase(actor.id)
	vocals.append(actor.id)
	var dest := Vector2(800,656) if playing==cameo else _stage_pos(playing)
	if from and actor.via!="":
		effects.note(origin-Vector2(0,82),dest-Vector2(0,73),GOLD)
	lights.hit(dest.x,playing.accent)
	bounce = 1.0
	app.sound.fx(db.cards[actor.id].sound,0,1.0)
	effects.burst(dest+Vector2(66,-45),playing.accent)
	if not hit_chorus and vocals.size() > stage.size() and _whole_band():
		hit_chorus = true
		meter.react(show.table.side,1.63)
		lights.flash = 1.0
		lights.flash_color = playing.accent
		effects.burst(Vector2(491,493),GOLD,true)
		effects.burst(Vector2(1114,493),MINT,true)
		app.sound.fx("crowd",-2 if not app.profile.reduced else -4)


func _whole_band() -> bool:
	for c in stage:
		if not vocals.has(c.key):
			return false
	return true


func coin_landed(hit:bool, invited:Array) -> void:
	reserved.append_array(invited)
	if not hit and not hit_chorus:
		meter.react(1-show.table.side,.75)


func perform(event:Dictionary,awards:Array,invited:Array) -> float:
	if drop_offer: hide_offer()
	if event.type != "coin":
		reserved.append_array(invited)
	var tempo: Dictionary = db.tempo
	var length := 0.0
	var lag := 0.0
	match event.type:
		"duet":
			var idx:int = event.index
			reserved.append(event.partner)
			lead = _card(event.id,"lead",event.slot,221)
			lead.singing(show.table.stage,event.slot,event.partner)
			stage[event.slot].singing(show.table.stage,event.slot,event.id)
			lead.mouse_filter = MOUSE_FILTER_IGNORE
			offstage.append(event.id)
			if gig.spectating() or show.table.side==0:
				lead.place(hand[idx].center(),hand[idx].rotation_degrees)
			else:
				lead.place(Vector2(1221,94),15)
				lead.scale = Vector2(.46,.46)
			playing = lead
			bounce = 1.0
			app.sound.fx("slap",3,1.0)
			length = tempo.duet
		"voice":
			_bring_on(event)
			length = tempo.get(event.actor.zone,tempo.voice)
			lag = .085 if playing==cameo else .0
		"coin":
			effects.coin(playing.center(),event.hit,invited)
			lag = Cheers.REVEAL
			length = maxf(tempo.coin,lag+.20)
		"echo":
			var other = _find_actor(event.other)
			if other:
				effects.note(playing.center(),other.center(),GOLD)
			app.sound.fx("swipe",-4)
			length = tempo.echo
			lag = .11
		"choice":
			if offers:
				offers.mark(event.id)
			lit_choice = event.id
			drop_offer = true
			app.sound.fx("slap",1,1.14)
			length = tempo.choice
		"invite":
			reserved.append(event.id)
		"keep":
			returning = event.id
			var c = _find_actor(event.id)
			if c:
				effects.note(playing.center(),c.center(),GOLD)
				effects.burst(c.center(),GOLD)
			app.sound.fx("deal",-1,1.12)
			length = tempo.echo
		"points":
			length = tempo.extra
		"finish":
			if event.voices >= 7: 
				app.sound.fx("claps",-5)
			if show.song.after.winner < 0:
				ending = true
				length = tempo.close
				_free_card(cameo)
				cameo = null
			else:
				length = .28
	if not awards.is_empty() and playing:
		var value := 0
		var stolen := false
		for a in awards:
			value += a.n
			stolen = stolen or a.steal
		var spot := Vector2(800,656) if playing==cameo else _stage_pos(playing)
		effects.add_hearts(spot+Vector2(-81,-115),value,awards.back().hearts,show.table.side,stolen,lag)
		length = maxf(length,lag+.47)
	return length


func _draw() -> void:
	if not pointer: return
	for pair in pointer.route:
		var p:Vector2 = Formation.stage(pair[0],stage.size())
		var q:Vector2 = Formation.stage(pair[1],stage.size())
		p.y += 163
		q.y += 163
		var d := 1 if p.x < q.x else -1
		var points := PackedVector2Array()
		for j in 26:
			var t := j/25.0
			var at := p.lerp(q,t)
			at.y += sin(PI*t)*24
			points.append(at)
			if j%2 == 0: draw_circle(at,3.8,GOLD,true,-1,true)
		pict("right" if d==1 else "left",points[14],16,GOLD)
	if not offer_data.is_empty() and not offers and can_answer:
		var text: String = db.say("ask."+offer_data.kind,{"name":db.name_of(offer_data.source)})
		var box := Rect2(530,489,540,55)
		slash(box,GOLD,16,4,DARK)
		line_text(text,box,27,DARK,bold())

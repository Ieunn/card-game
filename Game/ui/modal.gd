extends "res://ui/panel.gd"

const Pile=preload("res://ui/pile.gd")
var kind := ""
var panel := Rect2()
var heading := ""
var immediate := false
var history_y:=0.0
var highlight:Dictionary
var portraits:=[]
var bands:={}
var top:=0.0


func build(key:String) -> void:
	kind=key
	heading=db.say(key)
	mouse_filter=MOUSE_FILTER_STOP
	var w:=680
	var h:=370
	match kind:
		"show.decks":
			w=1308
			h=814
			heading=db.say("both_decks")
		"deck":
			w=934
			h=671
		"guide":
			w=868
			h=692
		"settings":
			w=708
			h=700
		"pause":
			w=610
			h=560
			heading=db.say("pause.title")
		"pick_lead":
			w=mini(1548,120+db.rules.leads.size()*302)
			h=535
		"level":
			w=918
			h=786
			heading=db.say("choose.rival")
		"watch":
			w=882
			h=287+int(not app.feature.is_empty())*195
			var rows:=clampi(app.profile.shows.size()-app.page*3,0,3)
			if rows>0: h+=rows*69+72
			heading=db.say("watch.select")
		"result":
			w=822
			h=658
			var gig=app.gig
			var t:Dictionary=gig.show.table
			var who:int=0 if gig.personal else t.winner
			if gig.show.last_play(who)<1: who=t.winner
			var performer:String=db.say(t.leads[t.winner])
			if t.leads[0]==t.leads[1]:
				performer=db.title(gig.show.header.bands[t.winner])
				if db.title(gig.show.header.bands[0])==db.title(gig.show.header.bands[1]):
					performer=db.say("left" if t.winner==0 else "right")
			heading=db.say("victory" if t.winner==0 else "loss") if gig.personal else db.say("winner",{"name":performer})
			highlight=gig.show.best(who)
		"replace": heading=db.say("confirm")
	panel=Rect2(800-w*.5,450-h*.5,w,h)
	top=panel.position.y
	if kind!="result": circle("close",Vector2(panel.end.x-22,top+17),"close","close",56)
	match kind:
		"show.decks":
			var stack:=Pile.new()
			add_child(stack)
			var pair:Array=app.gig.show.header.bands
			stack.compare(db,pair,top)
			for i in 2:
				var known:bool=app.profile.match_band(pair[i])>=0
				var full:bool=not known and app.profile.bands.size()>=db.rules.set_limit
				var label:String="collection.full" if full else "edit" if known else "copy"
				var b=btn("remix:"+str(i),Rect2(262+798*i,top+713,278,64),db.say(label),"ticket",PAPER if full or known else MINT,"" if full else "edit" if known else "collection",29)
				b.locked=full
		"deck":
			var stack:=Pile.new()
			add_child(stack)
			stack.setup(db,app.gig.show.table.decks[0])
		"guide":
			btn("ok",Rect2(672,top+575,256,73),db.say("ok"),"parade",GOLD,"check",37,-1.5)
		"settings": _build_settings()
		"pause":
			btn("continue",Rect2(617,top+138,366,72),db.say("continue"),"parade",GOLD,"play",37,-1)
			btn("guide",Rect2(623,top+237,172,61),db.say("guide"),"ticket",PAPER,"guide",27)
			btn("settings",Rect2(807,top+237,172,61),db.say("settings"),"ticket",PAPER,"settings",27)
			if app.gig.can_undo(): btn("undo",Rect2(623,top+329,356,60),db.say("undo"),"ticket",PAPER,"back",29)
			else: btn("repeat",Rect2(623,top+329,356,60),db.say("repeat"),"ticket",PAPER,"replay",29)
			btn("menu",Rect2(650,top+426,300,64),db.say("menu"),"tag",DARK,"",31)
		"pick_lead":
			var step:=minf(302,1460.0/db.rules.leads.size())
			for id in db.rules.leads:
				var rect:=Rect2(663+(portraits.size()-(db.rules.leads.size()-1)*.5)*step,top+145,274,324)
				var b=btn("singer:"+id,rect,"","label",DARK)
				b.accessibility_name=db.say(id)+" "+db.line(id)
				portraits.append(id)
		"level":
			var levels:Array=db.rules.rivals.keys()
			var width:=minf(212,782.0/levels.size())
			for i in levels.size():
				var k:String=levels[i]
				btn("level_select:"+k,Rect2(800+(i-(levels.size()-1)*.5)*width-width*.45,top+140,width*.9,63),db.say(k),"ticket",GOLD if app.profile.level==k else PAPER,"",32)
			portraits=[""]+db.rules.leads.keys()
			for i in portraits.size():
				var id:String=portraits[i]
				var cx:float=800+(i-(portraits.size()-1)*.5)*134
				var b=btn("rival_lead:"+id,Rect2(cx-58,top+218,116,130),"","label",DARK)
				b.accessibility_name=db.say("random") if id=="" else db.say(id)
				if id!="": b.tooltip_text=db.line(id)
			btn("opponent:",Rect2(546,top+371,508,58),db.say("any_band"),"ticket",MINT if app.profile.opponent=="" else PAPER,"replay",28)
			var rivals:Dictionary=app.profile.rivals()
			var page:int=app.rival_page
			var count:=ceili(rivals.size()/6.0)
			if count>1:
				circle("rival_page:"+str(posmod(page-1,count)),Vector2(380,top+528),"left","prev",42)
				circle("rival_next:"+str(posmod(page+1,count)),Vector2(1220,top+528),"right","next",42)
			var n:=mini(6,rivals.size()-page*6)
			for i in n:
				var id:String=rivals.keys()[i+page*6]
				var row:=floori(i/3.0)
				var x:=677.5+((i%3)-(mini(3,n-row*3)-1)*.5)*260
				var rect:=Rect2(x,top+(496 if n<4 else 452+row*83),245,71)
				var b=btn("opponent:"+id,rect,"","label",DARK)
				b.accessibility_name=db.title(rivals[id])
				bands[id]=rivals[id]
			btn("ok",Rect2(669,top+662,262,73),db.say("ok"),"parade",GOLD,"check",36,-1)
		"watch": _build_watch()
		"result": _build_result()
		_:
			var choice:Dictionary={"replace":["new","new"],"discard":["confirm_discard","abandon"],"empty":["confirm_clear","clear"],"erase.set":["confirm_erase","erase"]}
			var k:Array=choice[kind]
			btn("cancel",Rect2(545,top+217,227,68),db.say("cancel"))
			btn(k[0],Rect2(802,top+211,262,77),db.say(k[1]),"parade",GOLD,"",35,-1)
	if not app.profile.reduced and not immediate:
		pivot_offset=Vector2(800,450)
		scale=Vector2(.95,.95)
		modulate.a=.45
		var tween:=create_tween().set_parallel()
		tween.tween_property(self,"scale",Vector2.ONE,.13).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(self,"modulate:a",1,.095)


func _build_settings() -> void:
	for i in 2:
		var field:String=["music","effects"][i]
		var y:=top+130+i*76
		btn("volume:"+field+":-0.1",Rect2(756,y,51,48),"−","ticket",PAPER,"",32)
		btn("volume:"+field+":0.1",Rect2(1033,y,51,48),"+","ticket",PAPER,"",32)
	for i in 4:
		var k:String=["pace","motion","fullscreen","lang"][i]
		var v:String=[str(db.rules.speeds[app.profile.speed]).trim_suffix(".0")+"×",db.say("motion.low" if app.profile.reduced else "motion.full"),db.say("on" if app.profile.fullscreen else "off"),db.say("language."+db.locale)][i]
		btn(k,Rect2(808,top+279+i*75,273,52),v,"ticket",PAPER,"",28)
	btn("ok",Rect2(667,top+592,266,67),db.say("ok"),"parade",GOLD,"check",35,-1)


func _build_watch() -> void:
	btn("new_watch",Rect2(606,top+130,388,75),db.say("new_watch"),"parade",GOLD,"play",37,-1)
	history_y=top+240
	if not app.feature.is_empty():
		if app.features.size()>1:
			circle("prev_show",Vector2(422,top+333),"left","prev_show",52)
			circle("next_show",Vector2(1178,top+333),"right","next_show",52)
		btn("featured",Rect2(558,top+333,228,61),db.say("featured"),"ticket",PAPER,"watch",30)
		btn("swap",Rect2(814,top+333,228,61),db.say("take"),"ticket",MINT,"play",30)
		history_y=top+462
	for i in range(app.page*3,mini(app.profile.shows.size(),app.page*3+3)):
		var rec:Dictionary=app.profile.shows[i]
		var b=btn("record:"+str(i),Rect2(530,history_y+51+(i%3)*69,540,54),"","label",DARK)
		b.accessibility_name=db.title(rec.bands[0])+"  "+db.title(rec.bands[1])
	if app.profile.shows.size()>3:
		var y:=history_y+78+34.5*(clampi(app.profile.shows.size()-app.page*3,1,3)-1)
		if app.page==1: circle("more:0",Vector2(478,y),"left","prev",52)
		else: circle("more:1",Vector2(1122,y),"right","next",52)


func _build_result() -> void:
	var table:Dictionary=app.gig.show.table
	var clip=btn("highlight",Rect2(467,top+130,245,226),db.say("spot"),"duo")
	clip.photo=db.rules.leads[table.leads[highlight.who]].portrait
	clip.partner=db.cards[highlight.id].art if db.cards.has(highlight.id) else clip.photo
	clip.tooltip_text=clip.title
	btn("show.decks",Rect2(510,top+426,219,65),db.say("show.decks"),"ticket",MINT,"collection",30,1)
	btn("again",Rect2(759,top+419,332,76),db.say("again"),"parade",GOLD,"play",40,-1)
	if table.winner==1 and app.gig.personal and app.gig.show.last_play()>=1:
		btn("menu",Rect2(428,top+540,145,60),db.say("menu"),"tag",DARK,"",25)
		btn("rewatch",Rect2(581,top+540,155,60),db.say("rewatch"),"ticket",PAPER,"replay",26)
		btn("repeat",Rect2(749,top+540,206,60),db.say("repeat"),"ticket",PAPER,"",26)
		btn("retry",Rect2(968,top+540,206,60),db.say("retry"),"ticket",PAPER,"",26)
	else:
		btn("menu",Rect2(465,top+540,190,60),db.say("menu"),"tag",DARK,"",28)
		btn("rewatch",Rect2(670,top+540,211,60),db.say("rewatch"),"ticket",PAPER,"replay",27)
		btn("repeat",Rect2(898,top+540,238,60),db.say("repeat"),"ticket",PAPER,"",27)


func _process(_delta:float) -> void:
	if kind in ["pick_lead","watch","level"]: queue_redraw()


func _activate(key:String) -> void:
	super._activate("close" if key in ["ok","cancel","continue"] else key)


func _gui_input(event:InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		accept_event()
		if not panel.grow(30).has_point(event.position) and kind!="result": app.action("close")


func _draw() -> void:
	draw_rect(FULL.grow(100),Color("#0e061dd5"))
	round_box(Rect2(panel.position+Vector2(6,12),panel.size),BLACK,32)
	round_box(panel.grow(5),DARK,32)
	round_box(panel,Color("#291639"),28,4,PAPER)
	draw_set_transform(Vector2(800,top+67),-.029)
	var w:=clampf(FACE.get_string_size(heading,HORIZONTAL_ALIGNMENT_LEFT,-1,53).x+96,278,panel.size.x-95)
	slash(Rect2(-w*.5+3,-34,w,80),DARK,18)
	slash(Rect2(-w*.5,-40,w,80),PINK,18)
	line_text(heading,Rect2(-w*.5+31,-43,w-62,82),53,PAPER,FACE,HORIZONTAL_ALIGNMENT_CENTER,5)
	sparkle(Vector2(-w*.5-16,-19),16,GOLD)
	sparkle(Vector2(w*.5+13,17),23,GOLD)
	draw_set_transform(Vector2.ZERO)
	match kind:
		"guide":
			for i in 4:
				var y:=top+141+i*78
				portrait(["star","shark","mix","cherry"][i],Vector2(465,y+28),28,[GOLD,PINK,MINT,BLUE][i])
				line_text(db.say("guide."+str(i+1)),Rect2(518,y-6,679,68),27,PAPER,bold(),HORIZONTAL_ALIGNMENT_LEFT)
			line_text(db.say("guide.win",{"goal":db.rules.goal}),Rect2(467,top+468,666,67),41,GOLD)
		"settings":
			for i in 6:
				var k:String=["music","effects","clock","motion","fullscreen","language"][i]
				line_text(db.say(k),Rect2(523,top+126+i*75,226,58),28,PAPER,bold(),HORIZONTAL_ALIGNMENT_LEFT)
				if i<2:
					var value:float=app.profile.get(k)
					for j in 10:
						slash(Rect2(829+j*18,top+142+i*75,16,30),GOLD if j<roundi(value*10) else Color("#67495f"),4)
		"watch": _draw_history()
		"replace":
			line_text(db.say("replace"),Rect2(506,top+111,588,78),29,PAPER,bold())
		"result":
			var state:Dictionary=app.gig.show.table
			var points:String=str(state.hearts[0])+"   –   "+str(state.hearts[1])
			line_text(points,Rect2(732,top+145,370,131),103,PAPER,NUM)
			var msg:String=db.say("best",{"name":db.say(state.leads[highlight.who]),"n":highlight.n})
			paragraph(msg,Rect2(711,top+274,445,66),24,GOLD,2)
		"level":
			for id in portraits:
				var b=actions["rival_lead:"+id]
				var c:Vector2=b.position+Vector2(58,51)
				var selected:bool=id==app.profile.rival_lead
				var tone:=GOLD if b.over else MINT if selected else PAPER
				if selected: draw_circle(c,47,tone,true,-1,true)
				if id=="":
					disc(c,39,0,tone)
					line_text("?",Rect2(c-Vector2(26,35),Vector2(52,70)),53,PAPER,NUM,HORIZONTAL_ALIGNMENT_CENTER,6)
				else: portrait(db.rules.leads[id].portrait,c,39,tone)
				line_text(db.say("random" if id=="" else id),Rect2(c+Vector2(-58,49),Vector2(116,36)),24,tone)
			for id in bands:
				var b=actions["opponent:"+id]
				var c:Vector2=b.position
				var tone:=MINT if id==app.profile.opponent else GOLD if b.over else PAPER
				round_box(Rect2(c,b.size),DARK,16,3,tone)
				portrait(db.cards[bands[id].get("cover",bands[id].cards[0])].art,c+Vector2(38,35),25,tone)
				line_text(db.title(bands[id]),Rect2(c+Vector2(70,4),Vector2(162,61)),27,tone)
		"pick_lead":
			for id in portraits:
				var b=actions["singer:"+id]
				var p:Vector2=b.position
				var lead:Dictionary=db.rules.leads[id]
				var tone:=GOLD if id==app.screen.draft.lead else MINT if b.over else PAPER
				round_box(Rect2(p,b.size),tone,22,4,DARK)
				portrait(lead.portrait,p+Vector2(137,95),77,DARK)
				beat_badge(p+Vector2(201,146),lead.cost,GOLD,23)
				line_text(db.say(id),Rect2(p+Vector2(22,182),Vector2(230,55)),40,DARK)
				paragraph(db.line(id),Rect2(p+Vector2(18,237),Vector2(238,67)),21,DARK,3)


func _draw_history() -> void:
	if not app.feature.is_empty():
		var f:Dictionary=app.feature
		var y:=top+282
		round_box(Rect2(481,y-51,638,203),Color("#180e29"),26,2,Color("#69466d"))
		for i in 2:
			var color:=PINK if i==0 else MINT
			portrait(db.rules.leads[f.bands[i].lead].portrait,Vector2(530 if i==0 else 1070,y),30,color)
			line_text(db.title(f.bands[i]),Rect2(569 if i==0 else 891,y-29,140,58),27,PAPER)
			line_text(str(f.round[i]),Rect2(729 if i==0 else 815,y-34,56,68),45,color,NUM)
		line_text("–",Rect2(782,y-29,36,58),38,FAINT,NUM)
		if app.features.size()>1:
			for i in app.features.size():
				var x:float=800.0+(i-(app.features.size()-1)*.5)*21
				draw_circle(Vector2(x,y+132),5.2 if i==app.feature_index else 4,MINT if i==app.feature_index else Color("#6c486f"),true,-1,true)
	if not app.profile.shows.is_empty():
		line_text(db.say("history"),Rect2(498,history_y-10,604,48),24,FAINT,bold())
	for i in range(app.page*3,mini(app.profile.shows.size(),app.page*3+3)):
		var rec:Dictionary=app.profile.shows[i]
		var b=actions["record:"+str(i)]
		var y:float=b.position.y
		round_box(Rect2(b.position,b.size),GOLD if b.over else PAPER,15)
		pict("play",Vector2(563,y+27),16,DARK)
		line_text(db.title(rec.bands[0]),Rect2(591,y,152,54),23,DARK)
		line_text(str(rec.hearts[0])+" – "+str(rec.hearts[1]),Rect2(753,y,126,53),32,DARK,NUM)
		line_text(db.title(rec.bands[1]),Rect2(896,y,151,54),23,DARK)

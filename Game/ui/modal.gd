extends "res://ui/panel.gd"

const Card = preload("res://ui/card.gd")
var kind := ""
var panel := Rect2()
var heading := ""
var immediate := false
var history_y := 0.0
var highlight := {}
var bg := Color("#291639")


func build(type: String) -> void:
	kind = type
	mouse_filter = MOUSE_FILTER_STOP
	heading = db.say(kind)
	var w := 680
	var h := 565
	match kind:
		"guide":
			w = 815
			h = 621
		"level":
			w = maxi(620,db.rules.rivals.size()*262+102)
			h = 515
		"pause":
			w = 610
			h = 560
			heading = db.say("pause.title")
		"settings":
			w = 708
			h = 700
		"collection":
			w = 1230
			h = 808
		"watch":
			w = 790
			h = 475
			var rows := clampi(app.profile.shows.size()-app.page*3,0,3)
			if rows > 0:
				h += rows * 69 + 77
			if app.feature.is_empty(): h -= 190
			heading = db.say("watch.select")
		"result":
			w = 812
			h = 655
			var t = app.gig.show.table
			heading = db.say("winner",{"name":db.say("double" if t.winner==0 else t.rival)}) if not app.gig.personal else db.say("victory" if t.winner==0 else "loss")
			if t.winner==2: heading = db.say("draw")
			var who := 0 if app.gig.personal else int(t.peak[1]>t.peak[0])
			highlight = app.gig.show.highlight(who)
			highlight.who = db.say("you").to_lower() if app.gig.personal else db.say(t.rival if who else "double")
		"replace":
			h = 370
			heading = db.say("confirm")
	panel = Rect2(800-w*.5,450-h*.5,w,h)
	var top := panel.position.y
	if kind != "result":
		circle("close",Vector2(panel.end.x-24,top+20),"close","close",54)
	match kind:
		"guide":
			btn("confirm:close",Rect2(673,top+505,254,74),db.say("ok"),"parade",GOLD,"check",37,-1.5)
		"pause":
			btn("close_continue",Rect2(617,top+138,366,72),db.say("continue"),"parade",GOLD,"play",37,-1)
			btn("guide",Rect2(623,top+237,172,61),db.say("guide"),"ticket",PAPER,"guide",27)
			btn("settings",Rect2(807,top+237,172,61),db.say("settings"),"ticket",PAPER,"settings",27)
			if app.gig.can_undo():
				btn("undo",Rect2(623,top+329,356,60),db.say("undo"),"ticket",PAPER,"back",29)
			else:
				btn("repeat",Rect2(623,top+329,356,60),db.say("repeat"),"ticket",PAPER,"replay",29)
			btn("menu",Rect2(650,top+426,300,64),db.say("menu"),"tag",DARK,"",31)
		"level":
			var keys: Array = db.rules.rivals.keys()
			for i in keys.size():
				var k: String = keys[i]
				var offset := i-(keys.size()-1)*.5
				var b = btn("opponent:"+k,Rect2(800+offset*262-114,top+137,228,304),db.say(k),"profile",GOLD if k==app.profile.rival else PAPER,"",37,offset*2.0)
				b.photo = db.rules.rivals[k].portrait
				b.tag = db.say("mood."+k)
				b.quote = db.say("motto."+k)
				b.accessibility_name = " ".join([b.title,b.tag,b.quote])
		"settings":
			for i in 2:
				var field: String = ["music","effects"][i]
				var y := top+130+i*76
				btn("volume:"+field+":-0.1",Rect2(756,y,51,48),"−","ticket",PAPER,"",32)
				btn("volume:"+field+":0.1",Rect2(1033,y,51,48),"+","ticket",PAPER,"",32)
			for i in 4:
				var k: String = ["pace","motion","fullscreen","lang"][i]
				var v: String = [str(db.rules.speeds[app.profile.speed])+"×",db.say("motion.low" if app.profile.reduced else "motion.full"),db.say("on" if app.profile.fullscreen else "off"),db.say("language."+db.locale)][i]
				btn(k,Rect2(808,top+279+i*75,273,52),v,"ticket",PAPER,"",28)
			btn("confirm:close",Rect2(667,top+592,266,67),db.say("ok"),"parade",GOLD,"check",35,-1)
		"watch":
			btn("new_watch",Rect2(606,top+130,388,75),db.say("new_watch"),"parade",GOLD,"play",37,-1)
			history_y = top+239
			if not app.feature.is_empty():
				var score: Array = app.feature.round
				btn("featured",Rect2(535,top+340,214,63),db.say("featured"),"ticket",PAPER,"watch",31)
				btn("swap",Rect2(768,top+340,299,63),db.say("swap",{"a":score[0],"b":score[1]}),"ticket",MINT,"",30)
				history_y = top+466
			for i in range(app.page*3,mini(app.profile.shows.size(),app.page*3+3)):
				var rec: Dictionary = app.profile.shows[i]
				var prefix: String = db.say("double" if rec.get("watching",false) else "you")
				var text: String = prefix+"    "+str(rec.hearts[0])+"   –   "+str(rec.hearts[1])+"    "+db.say(rec.rival)
				btn("record:"+str(i),Rect2(530,history_y+51+(i%3)*69,540,54),text,"ticket",PAPER,"replay",27)
			if app.profile.shows.size()>3:
				var arrow_y := history_y + 78 + 34.5*(clampi(app.profile.shows.size()-app.page*3,1,3)-1)
				if app.page==1:
					circle("more:0",Vector2(478,arrow_y),"left","prev",52)
				else:
					circle("more:1",Vector2(1122,arrow_y),"right","next",52)
		"replace":
			btn("close_cancel",Rect2(531,top+224,227,64),db.say("cancel"))
			btn("new",Rect2(787,top+215,285,77),db.say("new"),"parade",GOLD,"play",35,-1)
		"collection":
			var list: Array = db.pools.house.duplicate()
			for pool in db.pools:
				if pool!="house":
					list.append_array(db.pools[pool])
			var total := ceili(list.size()/8.0)
			var batch: Array = list.slice(8*app.page, 8*(app.page+1))
			for i in batch.size():
				var c = Card.new()
				add_child(c)
				c.setup(db,batch[i],"book",i,224)
				c.mouse_filter = Control.MOUSE_FILTER_IGNORE
				var spot := Vector2(800+((i%4)-1.5)*270,450 if batch.size()<=4 else 293+floori(i/4.0)*306)
				c.place(spot)
			circle("page:"+str(posmod(app.page-1,total)),Vector2(678,top+748),"left","prev",54)
			circle("page:"+str(posmod(app.page+1,total)),Vector2(922,top+748),"right","next",54)
		"result":
			var clip = btn("highlight",Rect2(472,top+130,245,226),db.say("highlight"),"duo")
			clip.photo = db.cards[highlight.lead].art
			clip.partner = db.cards[highlight.partner].art
			clip.tooltip_text = clip.title
			btn("again",Rect2(634,top+419,332,76),db.say("again"),"parade",GOLD,"play",40,-1)
			if app.gig.show.table.winner==1 and db.rules.retry_songs<db.rules.rounds:
				btn("menu",Rect2(432,top+540,140,60),db.say("menu"),"tag",DARK,"",26)
				btn("rewatch",Rect2(582,top+540,157,60),db.say("rewatch"),"ticket",PAPER,"replay",26)
				btn("repeat",Rect2(754,top+540,196,60),db.say("repeat"),"ticket",PAPER,"",26)
				btn("retry",Rect2(965,top+540,207,60),db.counted("retry",db.rules.retry_songs),"ticket",PAPER,"",26)
			else:
				btn("menu",Rect2(465,top+540,190,60),db.say("menu"),"tag",DARK,"",28)
				btn("rewatch",Rect2(670,top+540,211,60),db.say("rewatch"),"ticket",PAPER,"replay",27)
				btn("repeat",Rect2(898,top+540,238,60),db.say("repeat"),"ticket",PAPER,"",27)
	if not app.profile.reduced and not immediate:
		pivot_offset = Vector2(800,450)
		scale = Vector2(.95,.95)
		modulate.a = .45
		var tween := create_tween().set_parallel()
		tween.tween_property(self,"scale",Vector2.ONE,.13).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(self,"modulate:a",1,.095)


func _activate(key:String) -> void:
	if key in ["confirm:close","close_cancel","close_continue"]:
		key = "close"
	if key in ["undo","repeat"]:
		app.dismiss()
	super._activate(key)


func _gui_input(event:InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if not panel.grow(28).has_point(event.position) and kind != "result":
			app.action("close")


func _draw() -> void:
	draw_rect(FULL.grow(100),Color("#0e061dca"))
	var top := panel.position.y
	round_box(Rect2(panel.position+Vector2(6,12),panel.size),BLACK,32)
	round_box(panel.grow(5),DARK,32)
	round_box(panel,bg,28,4,PAPER)
	draw_set_transform(Vector2(800,top+62),-.029)
	var w := clampf(FACE.get_string_size(heading,HORIZONTAL_ALIGNMENT_LEFT,-1,55).x+116,280,panel.size.x-95)
	slash(Rect2(-w*.5+3,-34,w,80),DARK,18)
	slash(Rect2(-w*.5,-40,w,80),PINK,18)
	line_text(heading,Rect2(-w*.5+32,-43,w-64,82),54,PAPER,FACE,HORIZONTAL_ALIGNMENT_CENTER,5)
	sparkle(Vector2(-w*.5-16,-19),16,GOLD)
	sparkle(Vector2(w*.5+13,17),23,GOLD)
	draw_set_transform(Vector2.ZERO)
	match kind:
		"guide":
			for i in 3:
				var y := top+146+i*83
				var lead: String = db.cards[db.pools.house[i]].art
				portrait(lead,Vector2(492,y+30),31,[GOLD,PINK,MINT][i])
				line_text(db.counted("guide."+str(i+1),db.rules.applause),Rect2(548,y-2,602,64),28,PAPER,bold(),HORIZONTAL_ALIGNMENT_LEFT)
			line_text(db.say("guide.win",{"rounds":db.number(db.rules.rounds)}),Rect2(468,top+412,666,68),39,GOLD)
		"settings":
			for i in 6:
				var k: String = ["music","effects","clock","motion","fullscreen","language"][i]
				line_text(db.say(k), Rect2(523,top+126+i*75,226,58),28,PAPER,bold(),HORIZONTAL_ALIGNMENT_LEFT)
				if i < 2:
					var value: float = app.profile.get(k)
					for j in 10:
						slash(Rect2(829+j*18,top+142+i*75,16,30),GOLD if j < roundi(value*10) else Color("#67495f"),4)
		"watch":
			if not app.feature.is_empty():
				var f:Dictionary = app.feature
				var c:float = top + 282
				round_box(Rect2(481,c-51,638,203),Color("#180e29"),26,2,Color("#69466d"))
				portrait("player",Vector2(621,c),29,PINK)
				portrait(db.rules.rivals[f.rival].portrait,Vector2(979,c),29,MINT)
				line_text(db.say("duel",{"a":db.say("double"),"b":db.say(f.rival)}),Rect2(669,c-32,262,62),37,PAPER)
			if not app.profile.shows.is_empty():
				line_text(db.say("history"),Rect2(498,history_y-10,604,48),24,FAINT,bold())
		"replace":
			line_text(db.say("replace"),Rect2(514,top+124,572,67),29,PAPER,bold())
		"collection":
			var total := ceili(db.cards.size()/8.0)
			line_text(str(app.page+1)+" / "+str(total),Rect2(730,top+720,140,50),39,PAPER,NUM)
		"result":
			var table:Dictionary = app.gig.show.table
			var left: String = highlight.lead
			var right: String = highlight.partner
			var points: String = str(table.hearts[0])+"   –   "+str(table.hearts[1])
			line_text(points,Rect2(739,top+142,365,132),103,PAPER,NUM)
			var msg: String = db.say("best",{"lead":db.name_of(left),"partner":db.name_of(right),"who":highlight.who,"n":highlight.n})
			line_text(msg,Rect2(716,top+268,414,70),25,GOLD,bold())

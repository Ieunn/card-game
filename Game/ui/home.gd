extends "res://ui/panel.gd"

var time := 0.0
var logo:TextureRect


func build() -> void:
	if db.locale=="zh_CN":
		logo=TextureRect.new()
		logo.texture=art("logo")
		logo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.size=Vector2(583,388)
		logo.position=Vector2(39,22)
		logo.pivot_offset=logo.size*.5
		logo.mouse_filter=Control.MOUSE_FILTER_IGNORE
		add_child(logo)
	var pending:bool=not app.profile.ongoing.is_empty()
	var cmd:="resume" if pending else "play"
	btn(cmd,Rect2(119,433,407,88),db.say(cmd),"parade",GOLD,"play",51,-2)
	btn("collection",Rect2(123,547,225,65),db.say("collection"),"ticket",PAPER,"collection",30,-2)
	btn("watch",Rect2(360,539,162,65),db.say("watch"),"ticket",PAPER,"watch",30,-2)
	var opponent=btn("level",Rect2(343,632,184,78),"","label",DARK,"",26,-2)
	opponent.tooltip_text=db.say("choose.rival")
	opponent.accessibility_name=opponent.tooltip_text
	var deck=btn("active_set",Rect2(121,639,192,74),"","label",DARK,"",26,-2)
	deck.tooltip_text=db.title(app.profile.band)
	deck.accessibility_name=deck.tooltip_text
	if pending:
		btn("replace",Rect2(162,735,314,55),db.say("new"),"label",DARK,"new",28)
	circle("exit",Vector2(59,839),"exit","exit",52)
	circle("guide",Vector2(1367,65),"guide","guide")
	circle("mute",Vector2(1449,65),"silent" if app.profile.muted else "vol","unmute" if app.profile.muted else "mute")
	circle("settings",Vector2(1531,65),"settings","settings")


func _activate(k:String) -> void:
	super._activate("collection" if k=="active_set" else k)


func _process(delta:float) -> void:
	if app.overlay: return
	if not app.profile.reduced:
		time+=delta
		if logo!=null:
			logo.rotation=sin(time*2.826)*.012
			logo.position.y=25+sin(time*2.826)*3.3
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(art("cover"),FULL,false)
	if db.locale!="zh_CN":
		draw_set_transform(Vector2(315,190),-.104)
		line_text(db.say("logo.top"),Rect2(-257,-170,522,195),155,PAPER,NUM,HORIZONTAL_ALIGNMENT_CENTER,19)
		line_text(db.say("logo.bottom"),Rect2(-252,-45,538,244),225,GOLD,NUM,HORIZONTAL_ALIGNMENT_CENTER,22)
		draw_set_transform(Vector2.ZERO)
	var rival:String=app.profile.rival_lead
	draw_set_transform(Vector2(320,673),-.035)
	var ally:Color=GOLD if actions.active_set.over else PAPER
	var other:Color=GOLD if actions.level.over else PAPER
	round_box(Rect2(-200,-35,408,71),Color("#180d25e3"),35,2,Color("#a77c9d"))
	portrait(db.rules.leads[app.profile.band.lead].portrait,Vector2(-164,0),27,ally)
	line_text(db.title(app.profile.band),Rect2(-128,-31,112,62),27,ally)
	line_text("VS",Rect2(-14,-30,52,60),30,PINK,NUM)
	if rival=="":
		disc(Vector2(72,0),26,time*.8,MINT)
		line_text("?",Rect2(55,-25,34,47),30,PAPER,NUM,HORIZONTAL_ALIGNMENT_CENTER,6)
	else:
		portrait(db.rules.leads[rival].portrait,Vector2(72,0),25,other)
	line_text(db.say(app.profile.level),Rect2(106,-31,66,62),25,other)
	pict("right",Vector2(184,0),12,other)
	draw_set_transform(Vector2.ZERO)
	for i in 8:
		var pos := Vector2([692,914,631,1421,1509,1234,1002,701][i],[289,92,721,419,672,585,784,566][i])
		var f := sin(time*3.8+i*2.5)
		sparkle(pos,4+11*pow(.5+.5*f,2),PAPER if i%2==0 else GOLD,.26,f*.25)

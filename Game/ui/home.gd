extends "res://ui/panel.gd"

var time := 0.0
var logo: TextureRect


func build() -> void:
	if db.locale == "zh_CN":
		logo = TextureRect.new()
		logo.texture = art("logo")
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.size = Vector2(583,388)
		logo.position = Vector2(39,22)
		logo.pivot_offset = logo.size*.5
		logo.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(logo)
	var pending: bool = not app.profile.ongoing.is_empty()
	btn("resume" if pending else "play",Rect2(122,440,405,88),db.say("resume" if pending else "play"),"parade",GOLD,"play",51,-2)
	btn("watch",Rect2(128,550,194,65),db.say("watch"),"ticket",PAPER,"watch",30,-2)
	btn("collection",Rect2(334,543,188,65),db.say("collection"),"ticket",PAPER,"collection",29,-2)
	var row = btn("level",Rect2(136,636,376,78),"","label",DARK,"",26, -2)
	row.tooltip_text = db.say("level")
	row.accessibility_name = db.say("level")
	if pending:
		btn("replace",Rect2(165,735,314,55),db.say("new"),"label",DARK,"new",28)
	circle("exit",Vector2(59,839),"exit","exit",52)
	circle("guide",Vector2(1367,65),"guide","guide")
	circle("mute",Vector2(1449,65),"silent" if app.profile.muted else "vol","unmute" if app.profile.muted else "mute")
	circle("settings",Vector2(1531,65),"settings","settings")


func _process(delta:float) -> void:
	if app.profile.reduced or app.overlay:
		return
	time += delta
	if logo != null:
		logo.rotation = sin(time*2.826)*.012
		logo.position.y = 25+sin(time*2.826)*3.3
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(art("cover"),FULL,false)
	if db.locale != "zh_CN":
		draw_set_transform(Vector2(315,190),-.104)
		line_text(db.say("logo.top"),Rect2(-257,-170,522,195),155,PAPER,NUM,HORIZONTAL_ALIGNMENT_CENTER,19)
		line_text(db.say("logo.bottom"),Rect2(-252,-45,538,244),225,GOLD,NUM,HORIZONTAL_ALIGNMENT_CENTER,22)
		draw_set_transform(Vector2.ZERO)
	var r: String = app.profile.rival
	var over = actions.has("level") and actions.level.over
	draw_set_transform(Vector2(318,678),-.035)
	var tone: Color = GOLD if over else PAPER
	round_box(Rect2(-183,-36,377,72),Color("#180d25da"),36,2,tone if over else Color("#97697f"))
	portrait(db.rules.rivals[r].portrait,Vector2(-148,0),28,tone)
	line_text(db.say("opponent"),Rect2(-103,-32,70,64),20,FAINT,bold())
	line_text(db.say(r),Rect2(-23,-36,85,72),32,tone,FACE)
	line_text(db.say("mood."+r),Rect2(69,-30,61,60),19,tone,bold())
	pict("right",Vector2(159,0),15,tone)
	draw_set_transform(Vector2.ZERO)
	for i in 8:
		var pos := Vector2([692,914,631,1421,1509,1234,1002,701][i],[289,92,721,419,672,585,784,566][i])
		var f := sin(time*3.8+i*2.5)
		sparkle(pos, 4+11*pow(.5+.5*f,2),PAPER if i%2==0 else GOLD,.26,f*.25)

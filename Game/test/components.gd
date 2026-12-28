extends SceneTree

const Home = preload("res://ui/home.gd")
const Sound = preload("res://app/sound.gd")
const Profile = preload("res://app/profile.gd")
const Card = preload("res://ui/card.gd")
const Catalog = preload("res://content/catalog.gd")

func _init() -> void:
	var db = Catalog.new()
	for s in [Home,Sound,Card]:
		var n = s.new()
		n.free()
	var p = Profile.new(db,false)
	print(p.rival," ", db.line("queen"))
	quit()

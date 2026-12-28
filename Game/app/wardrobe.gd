extends RefCounted

var catalog: Dictionary
var owned := []
var worn := {}
var _unavailable := []
var _previous := {}
var tickets := 0


func _init(shop: Dictionary, save_data: Dictionary = {}) -> void:
	catalog = shop.packs
	tickets = shop.tickets
	var saved = save_data.get("owned")
	if saved is Array:
		for key in saved:
			if not key is String or owned.has(key) or _unavailable.has(key):
				continue
			if not catalog.has(key):
				_unavailable.append(key)
				continue
			owned.append(key)
			tickets = maxi(0, tickets - catalog[key].price)
	var outfit = save_data.get("worn")
	if outfit is Dictionary:
		for kind in outfit:
			var id = outfit[kind]
			if owned.has(id) and catalog[id].type == kind:
				worn[kind] = id
			elif _unavailable.has(id):
				_previous[kind] = id


func select(key: String) -> bool:
	if not catalog.has(key):
		return false
	var pack: Dictionary = catalog[key]
	if not owned.has(key):
		if tickets < pack.price:
			return false
		tickets -= pack.price
		owned.append(key)
	_previous.erase(pack.type)
	if worn.get(pack.type) == key:
		worn.erase(pack.type)
	else:
		worn[pack.type] = key
	return true


func export_data() -> Dictionary:
	return {"owned": owned + _unavailable, "worn": _previous.merged(worn)}


func clothing() -> Dictionary:
	return {"outfit": worn.get("outfit", ""), "sleeve": worn.get("sleeve", "")}

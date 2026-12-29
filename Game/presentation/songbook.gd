extends RefCounted

const PrintCache = preload("res://presentation/print_cache.gd")

var cache: PrintCache
var lettering: Dictionary
var folder: String
var revision: String
var signature: String
var locale: String
var words: Dictionary
var lines: Dictionary
var cards: Dictionary
var rules: Dictionary
var skills: Dictionary
var shop: Dictionary
var mix: Dictionary
var tempo: Dictionary
var _order := {}


func _init(data: Dictionary, language: String) -> void:
	folder = data.folder
	revision = data.revision
	signature = data.signature
	locale = language
	words = data.words
	lines = data.lines
	cards = data.cards
	rules = data.rules
	skills = rules.leads.merged(rules.talents)
	shop = data.shop
	mix = data.mix
	tempo = data.tempo
	lettering = data.lettering
	cache = PrintCache.new(self)
	for id in cards:
		_order[id] = _order.size()


func say(key: String, data: Dictionary = {}) -> String:
	var phrase: String = words[locale].get(key, "")
	return phrase if data.is_empty() else phrase.format(data)


func name_of(id: String) -> String:
	if rules.talents.has(id):
		return say("skill." + id)
	return say("card." + id if cards.has(id) else id)


func line(id: String) -> String:
	return lines[locale][id]


func number(n: int) -> String:
	var digits := say("digits")
	return digits[n] if n >= 0 and n < digits.length() else str(n)


func title(band: Dictionary) -> String:
	if band.has("name"):
		return band.name
	if band.has("preset") and words[locale].has("set." + band.preset):
		return say("set." + band.preset)
	return say("their.band", {"lead": say(band.lead)})


func portrait_of(lead: String, look: Dictionary = {}) -> String:
	var id = look.get("outfit", "")
	if shop.packs.has(id):
		return shop.packs[id].art[lead]
	return rules.leads[lead].portrait


func by_cost(a: String, b: String) -> bool:
	return cards[a].cost < cards[b].cost if cards[a].cost != cards[b].cost else _order[a] < _order[b]

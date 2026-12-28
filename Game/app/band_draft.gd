extends RefCounted

enum { IGNORE, LIMIT, CHOOSE, CANCEL, REPLACE, ADD, REMOVE }

var db
var band: Dictionary
var dirty := false
var _index: int
var _title: String


func _init(catalog, source: Dictionary, index := -1) -> void:
	db = catalog
	band = source.duplicate(true)
	_index = index
	_title = db.title(band)


func compose(profile, empty: bool) -> void:
	_index = -1
	if empty:
		var number: int = 1 + profile.bands.filter(func(b): return not b.has("preset")).size()
		band = {"lead": band.lead, "cards": [], "name": db.say("userband", {"n": number})}
	else:
		var title: String = db.title(band)
		if not band.has("remix_of"):
			title = db.say("copy.title", {"title": title})
		band.name = title.left(20)
		for key in ["preset", "rid", "remix_of", "style"]:
			band.erase(key)
	_title = db.title(band)


func reset() -> void:
	band = db.starter(band.preset)
	_title = db.title(band)
	dirty = true


func clear() -> void:
	band.cards.clear()
	dirty = true


func change_lead(lead: String) -> void:
	band.lead = lead
	band.cards = band.cards.filter(func(id): return db.allowed(id, lead))
	dirty = true


func can_add(id: String) -> bool:
	return db.allowed(id, band.lead) and band.cards.count(id) < db.rules.copies


func change(id: String, add: bool, incoming: String) -> int:
	var cards: Array = band.cards
	if add:
		if not can_add(id):
			return LIMIT
		if cards.size() >= db.rules.deck_size:
			return CHOOSE
		cards.append(id)
	else:
		var index := cards.find(id)
		if index < 0:
			return IGNORE
		if incoming == "":
			cards.remove_at(index)
		elif incoming == id:
			return CANCEL
		elif not can_add(incoming):
			return LIMIT
		else:
			cards[index] = incoming
			dirty = true
			return REPLACE
	dirty = true
	return ADD if add else REMOVE


func commit(profile, label: String) -> int:
	var entry := band.duplicate(true)
	if label != "" and label != _title:
		entry.name = label
	if not entry.cards.is_empty() and not entry.cards.has(entry.get("cover")):
		entry.cover = entry.cards.front()
	entry.edited = true
	if not db.valid_set(entry):
		return -1
	if _index < 0:
		if profile.bands.size() >= db.rules.set_limit:
			return -1
		_index = profile.bands.size()
		profile.bands.append(entry)
	else:
		profile.bands[_index] = entry
	profile.selected = _index
	profile.save()
	return _index

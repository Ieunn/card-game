extends "res://ui/shared/ink.gd"

const Card = preload("res://ui/shared/card.gd")
var columns := []
var group := -1
var current := -1
var preview
var spread := false
var origin := 0.0


func _prepare(catalog) -> void:
	db = catalog
	size = FULL.size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func setup(catalog, remaining: Array) -> void:
	_prepare(catalog)
	column(remaining, 418, 490)
	if not columns[0].items.is_empty():
		pick(0, 0)


func compare(catalog, bands: Array, top: float) -> void:
	_prepare(catalog)
	spread = true
	origin = top
	for i in 2:
		column(bands[i].cards, 195 + i * 798, top + 440, bands[i])
	pick(0, 0)


func column(cards: Array, x: float, cy: float, band: Dictionary = {}) -> void:
	var counts := {}
	for id in cards:
		counts[id] = counts.get(id, 0) + 1
	var items := counts.keys()
	items.sort_custom(db.by_cost)
	var step := minf(49, 496.0 / maxi(1, items.size()))
	var h: float = items.size() * step
	columns.append(
		{"items": items, "counts": counts, "step": step, "bounds": Rect2(x, cy - h * .5, 412, h), "band": band}
	)


func pick(col: int, idx: int) -> void:
	var items: Array = columns[col].items
	if (group == col and idx == current) or idx < 0 or idx >= items.size():
		return
	group = col
	current = idx
	if preview:
		remove_child(preview)
		preview.queue_free()
	preview = Card.new()
	add_child(preview)
	preview.setup(db, items[idx], "view", 308 if spread else 300)
	preview.place(Vector2(800, origin + 423) if spread else Vector2(1034, 492), 1.5)
	queue_redraw()


func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion or e is InputEventMouseButton:
		for i in columns.size():
			var col: Dictionary = columns[i]
			if col.bounds.has_point(e.position):
				pick(i, floori((e.position.y - col.bounds.position.y) / col.step))


func _draw() -> void:
	for i in columns.size():
		var col: Dictionary = columns[i]
		var area: Rect2 = col.bounds
		if spread:
			var tint: Color = PINK if i == 0 else MINT
			var pos := Vector2(area.position.x, origin + 137)
			var b: Dictionary = col.band
			portrait(db.rules.leads[b.lead].portrait, pos + Vector2(42, 0), 39, tint)
			line_text(
				db.title(b), Rect2(pos + Vector2(96, -35), Vector2(313, 70)), 37, PAPER, FACE, HORIZONTAL_ALIGNMENT_LEFT
			)
		for j in col.items.size():
			var id: String = col.items[j]
			var r := Rect2(area.position + Vector2(0, j * col.step), Vector2(area.size.x, col.step - 2))
			var active: bool = i == group and j == current
			var tone := GOLD if active else Color("#45234d") if j % 2 == 0 else Color("#361d42")
			card_row(db, id, r, tone, active, col.counts[id])

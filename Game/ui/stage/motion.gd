extends RefCounted

const Card = preload("res://ui/shared/card.gd")
const Formation = preload("res://ui/stage/formation.gd")


static func update(v, dt: float, immediate := false) -> void:
	var t := 1.0 if immediate or v.app.prefs.reduced else 1 - exp(-dt * v.db.tempo.card_response)
	var pick: bool = v.playable() and v.state.offers.is_empty()
	var hold: int = v.pointer.held
	var selected: int = v.pointer.selected if v.pointer.selected != -1 else hold
	var hover: int = v.pointer.hot if v.pointer.moved else -1
	var targeting: bool = selected != -1 and not v.pointer.choices.has(0)
	var opened: bool = v.opening()
	var slot: int = v.pointer.gap
	var lifted: int = v.pointer.pushed
	var final_size: int = v.state.slots if slot >= 0 else 0
	var idx := 0
	for row in [v.cards.stage, v.cards.hand]:
		var n: int = row.size()
		for i in n:
			var c = row[i]
			var scene: bool = c.zone == "stage"
			var over: bool = hover == c.uid and (selected == -1 or targeting and scene)
			var active: bool = c.uid == selected
			var bob: bool = c.uid == v.focused and v.flick > 0.0
			var drag: bool = v.pointer.dragging and c.uid == hold and not scene
			var dest: Vector2
			var angle := 0.0
			var w := 0.0
			if scene:
				dest = Formation.stage(i, n)
				w = Formation.stage_width(n)
				if slot >= 0:
					if c.uid == lifted:
						dest = Vector2(185, 135)
						w = 91
						angle = -16
					else:
						dest = Formation.stage(idx + int(idx >= slot), final_size)
						w = Formation.stage_width(final_size)
						idx += 1
				if over or active:
					dest.y -= 9
					w += 7
				if bob and not v.app.prefs.reduced:
					var f := sin(v.flick * PI)
					dest.y -= 12 * f
					angle = f * (-2.2 if i % 2 else 2.2)
					w += 14 * f
			elif opened:
				dest = Formation.opening(i, n)
				w = 244.0 if n < 5 else 232.0
				if over:
					dest.y -= 10
			else:
				dest = Formation.hand(i, n)
				w = Formation.hand_width(n)
				angle = Formation.fan(i, n)
				if active or over and v.cards.offers.is_empty():
					dest.y = 663.0 if not active else 642.0
					w = 245.0 if not active else 223.0
					angle = 0
				if drag:
					dest = (v.pointer.pos + Vector2(0, 91)).clamp(Vector2(115, 165), Vector2(1485, 751))
					w = 178
					angle = -3 if dest.x < 800 else 3
					if slot >= 0:
						dest = Formation.stage(slot, final_size) + Vector2(0, 12)
						angle = -2
						w = Formation.stage_width(final_size) - 10
			c.z_index = (
				68 if opened and not scene else 34 if active or drag else 20 if over else 4 + i if scene else 10 + i
			)
			var s := 1.0 - exp(-dt * v.db.tempo.drag_response) if drag and not immediate and not v.app.prefs.reduced else t
			c.position = c.position.lerp(dest - c.pivot_offset, s)
			c.scale = c.scale.lerp(Vector2.ONE * w / Card.W, s)
			c.rotation_degrees = lerpf(c.rotation_degrees, angle, s)
			var valid: bool = targeting and scene and c.uid in v.pointer.choices
			var allowed: bool = opened or not pick or v.state.hints[c.uid].missing == 0
			c.status(c.cost, c.points, allowed, active or valid and over or bob)
			var tint := Color.WHITE
			if targeting and not valid and not active:
				tint = Color("#ada0ac")
			if c.uid == lifted:
				tint = Color("#ffa999dc")
			if v.gig.spectating() and v.cards.reveal:
				tint = Color("#ada0ba")
			if not scene and not v.gig.spectating() and v.state.side == 1 and not opened:
				tint = Color("#b2a9ba")
			c.modulate = c.modulate.lerp(tint, t)
	for i in v.cards.offers.size():
		var c = v.cards.offers[i]
		var over: bool = hover == c.uid and v.playable()
		var dest := Formation.offer(i, v.cards.offers.size())
		if over:
			dest.y -= 14
		c.position = c.position.lerp(dest - c.pivot_offset, t)
		c.status(c.cost, c.points, true, over)

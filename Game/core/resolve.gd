extends RefCounted

var engine
var timeline := []
var steps := 0
var fired := {}


func _init(catalog) -> void:
	engine = catalog.engine


func apply(table: Dictionary, move: Variant, animate := false) -> bool:
	var result: Dictionary = engine.Submit(table, move, animate)
	if result.is_empty():
		return false
	table.clear()
	table.merge(result.table)
	timeline = result.frames
	steps = result.steps
	fired = {"random": true} if result.random else {}
	return true

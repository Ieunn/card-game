extends "res://core/strategy.gd"


func _init(catalog, rule: String) -> void:
	super(catalog, "ace" if rule == "planner" else catalog.rules.autoplay)
	mode = rule

extends RefCounted

signal navigate(key: String)

var db
var player
var prefs: Dictionary
var sound
var link
var gig
var overlay: Control
var exiting := false

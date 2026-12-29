extends SceneTree

const Probe = preload("res://test/LinkProbe.cs")
var probe = Probe.new()


func _initialize() -> void:
	# Keep the probe inside the same packet budget as the shipping client.
	Engine.max_fps = 15
	var args := OS.get_cmdline_user_args()
	probe.Run(self, args[0], args[1])

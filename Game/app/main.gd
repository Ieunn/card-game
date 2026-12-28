extends "res://app/boot.gd"

var demo := false


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	demo = "--demo" in args
	var index := args.find("--profile")
	if index >= 0:
		var value := args[index + 1] if index + 1 < args.size() else ""
		if not value.is_valid_int() or value.length() > 4 or value.to_int() < 1:
			printerr("Expected --profile followed by a number between 1 and 9999")
			get_tree().quit(2)
			return
		if value.to_int() != 1:
			save_path = "user://tour-%d.json" % value.to_int()
			local_cache = "user://session-%d.json" % value.to_int()
	testing = demo
	super()
	if demo:
		await get_tree().create_timer(1.5).timeout
		if not exiting and not gig and not overlay:
			var reels := Store.read("res://data/feature.json")
			for id in reels:
				var sample = reels[id]
				if Show.valid_header(db, sample):
					var preview := Show.new(db, sample, false)
					if preview.restore(sample) and preview.table.winner >= 0:
						enter("demo", sample)
						return
			enter("demo")


func finish_show() -> void:
	super()
	if demo:
		var closing_screen = overlay
		await get_tree().create_timer(2.65).timeout
		if is_instance_valid(closing_screen) and overlay == closing_screen:
			if OS.is_stdout_verbose():
				print("Encore demo complete ", gig.show.table.hearts)
			request_exit()

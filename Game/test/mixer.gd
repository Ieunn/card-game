extends SceneTree

const Fixtures = preload("res://test/Fixtures.cs")
const Sound = preload("res://presentation/sound.gd")
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAILED audio ", label)
		failures += 1


func run() -> void:
	var data: Dictionary = Fixtures.Inspect("")
	var mix: Dictionary = data.mix
	var prefs := {"music": .6, "effects": .7, "muted": false}
	var sound := Sound.new()
	root.add_child(sound)
	sound.setup(prefs, mix, data.folder)
	if sound.tracks.is_empty():
		sound.load_tracks(data.folder)
	for id in mix.clips:
		check(sound.tracks.has(id) and sound.tracks[id].get_length() > 0, id)
	check(sound.fx_group.size() == mix.channels, "channel count")
	check(sound.current == mix.playlist.front() and sound.song.playing, "music starts")
	for id in mix.playlist:
		check(sound.current == id and mix.bpm[id] > 0, "playlist order")
		check(is_equal_approx(sound.song.volume_db, linear_to_db(prefs.music) + mix.bed + mix.clips[id]), "mix gain")
		await process_frame
		sound.song.finished.emit()
	check(sound.current == mix.playlist.front(), "loop")
	for i in mix.channels + 1:
		sound.fx("slap", -2, 1.1)
	var first: AudioStreamPlayer = sound.fx_group.front()
	check(first.stream == sound.tracks.slap and is_equal_approx(first.pitch_scale, 1.1), "reuse channel")
	check(is_equal_approx(first.volume_db, linear_to_db(prefs.effects) + mix.clips.slap - 2), "effect gain")
	prefs.muted = true
	sound.sync()
	sound.fx("flip")
	check(AudioServer.is_bus_mute(0) and not first.playing and sound.beat() == 0, "mute")
	prefs.muted = false
	sound.sync()
	check(not AudioServer.is_bus_mute(0), "unmute")
	await sound.shutdown()
	check(sound.tracks.is_empty() and not sound.song.playing and first.stream == null, "shutdown")
	sound.queue_free()
	await process_frame
	if failures == 0:
		print("PASS audio ", mix.clips.size(), " streams, playlist, gain, mute, channels, shutdown")
	quit(0 if failures == 0 else 1)

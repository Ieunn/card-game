extends Node

const Media = preload("res://presentation/media.gd")
var prefs
var tuning: Dictionary
var tracks: Dictionary = {}
var fx_group := []
var head := 0
var song: AudioStreamPlayer
var current := ""
var playlist: Array[String] = []
var latency := .0


func setup(settings, config: Dictionary, folder := "") -> void:
	latency = AudioServer.get_output_latency()
	prefs = settings
	tuning = config
	song = AudioStreamPlayer.new()
	add_child(song)
	song.finished.connect(_next)
	sync()
	# A dummy device has no listener. Movie Maker still needs the offline mix.
	if AudioServer.get_driver_name() == "Dummy" and Engine.get_write_movie_path().is_empty():
		return
	load_tracks(folder)


func load_tracks(folder: String) -> void:
	for i in tuning.channels:
		var effect := AudioStreamPlayer.new()
		add_child(effect)
		fx_group.append(effect)
	for key in tuning.clips:
		var stream := Media.sound(folder, key)
		if stream:
			tracks[key] = stream
	for key in tuning.playlist:
		if tracks.has(key):
			playlist.append(key)
	_next()


func sync() -> void:
	AudioServer.set_bus_mute(0, prefs.muted)
	song.volume_db = _music_level()
	if prefs.muted or prefs.effects <= 0:
		for player in fx_group:
			player.stop()


func _music_level() -> float:
	if prefs.muted or prefs.music <= 0:
		return -80.0
	return linear_to_db(prefs.music) + tuning.bed + tuning.clips.get(current, 0)


func beat() -> float:
	if not song.playing or prefs.muted or prefs.music <= 0:
		return 0.0
	var time := song.get_playback_position() + AudioServer.get_time_since_last_mix() - latency
	var bpm: float = tuning.bpm[current]
	return .5 + .5 * cos(time * TAU * bpm / 60.0)


func _next() -> void:
	if playlist.is_empty():
		return
	current = playlist[(playlist.find(current) + 1) % playlist.size()]
	var stream: AudioStreamOggVorbis = tracks[current]
	stream.loop = false
	song.stream = stream
	song.volume_db = _music_level()
	song.play()


func fx(id: String, shift := 0.0, pitch := 1.0) -> void:
	if prefs.muted or prefs.effects <= .001 or not tracks.has(id):
		return
	var player: AudioStreamPlayer = fx_group[head]
	head = (head + 1) % fx_group.size()
	player.stream = tracks[id]
	player.volume_db = linear_to_db(prefs.effects) + float(tuning.clips[id]) + shift
	player.pitch_scale = pitch
	player.play()


func shutdown() -> void:
	if tracks.is_empty():
		return
	stop_all()
	# Let the driver mix the stop commands and release the previous buffer.
	var until_mix := AudioServer.get_time_to_next_mix()
	var period := AudioServer.get_time_since_last_mix() + until_mix
	await get_tree().process_frame
	await get_tree().create_timer(until_mix + period, true, false, true).timeout


func stop_all() -> void:
	playlist.clear()
	current = ""
	song.stop()
	song.stream = null
	for player in fx_group:
		player.stop()
		player.stream = null
	tracks.clear()


func _exit_tree() -> void:
	if not tracks.is_empty():
		stop_all()

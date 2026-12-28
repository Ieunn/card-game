extends Node

const Media = preload("res://content/media.gd")
var prefs
var tuning: Dictionary
var tracks: Dictionary = {}
var fx_group := []
var head := 0
var song: AudioStreamPlayer
var current := ""
var fade: Tween
var latency := .0


func setup(settings, config: Dictionary, folder := "") -> void:
	latency = AudioServer.get_output_latency()
	prefs = settings
	tuning = config
	song = AudioStreamPlayer.new()
	add_child(song)
	sync()
	# A dummy device has no listener. Movie Maker still needs the offline mix.
	if AudioServer.get_driver_name()=="Dummy" and Engine.get_write_movie_path().is_empty():
		return
	for i in 12:
		var effect := AudioStreamPlayer.new()
		add_child(effect)
		fx_group.append(effect)
	for key in tuning.clips:
		var stream := Media.sound(folder,key)
		if stream: tracks[key] = stream


func sync() -> void:
	AudioServer.set_bus_mute(0,prefs.muted)
	song.volume_db = _music_level()
	if prefs.muted or prefs.effects <= 0:
		for player in fx_group:
			player.stop()


func _music_level() -> float:
	if prefs.muted or prefs.music <= 0:
		return -80.0
	return linear_to_db(prefs.music) + tuning.bed + tuning.clips.get(current,0)


func beat() -> float:
	if not song.playing or prefs.muted or prefs.music<=0:
		return 0.0
	var time := song.get_playback_position() + AudioServer.get_time_since_last_mix() - latency
	var bpm: float = tuning.get("bpm",{}).get(current,108)
	return .5+.5*cos(time * TAU * bpm/60.0)


func play(track: String) -> void:
	if track == current or not tracks.has(track):
		return
	if fade and fade.is_running():
		fade.kill()
	current = track
	fade = create_tween()
	if song.playing:
		fade.tween_property(song,"volume_db",-48.0,.22)
	fade.tween_callback(_start_music.bind(track))


func _start_music(track: String) -> void:
	if not tracks.has(track): return
	var stream: AudioStreamOggVorbis = tracks[track]
	stream.loop = true
	song.stream = stream
	song.volume_db = _music_level()
	song.play()


func fx(id: String, shift := 0.0, pitch := 1.0) -> void:
	if prefs.muted or prefs.effects <= .001 or not tracks.has(id):
		return
	var player: AudioStreamPlayer = fx_group[head]
	head = (head+1)%fx_group.size()
	player.stream = tracks[id]
	player.volume_db = linear_to_db(prefs.effects) + float(tuning.clips[id]) + shift
	player.pitch_scale = pitch
	player.play()


func shutdown() -> void:
	if tracks.is_empty(): return
	stop_all()
	# Give the audio thread its next mix before the tree is released.
	await get_tree().create_timer(.16,true,false,true).timeout


func stop_all() -> void:
	if fade and fade.is_valid():
		fade.kill()
	current = ""
	if is_instance_valid(song):
		song.stop()
		song.stream = null
	for player in fx_group:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
	tracks.clear()


func _exit_tree() -> void:
	stop_all()

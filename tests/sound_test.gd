extends SceneTree
## Checks that there is never too much sound at once, and that every sound that is asked for exists.
## Run: godot --headless --path . -s tests/sound_test.gd

var failures := 0


func _initialize() -> void:
	Sound.play("click")
	_check(Sound.me == null, "without sound, asking for one does nothing")
	var sound := Sound.new()
	root.add_child(sound)
	await process_frame
	sound.effects_on = true
	var names := {}
	var finder := RegEx.create_from_string("Sound\\.play\\(([^)]*)")
	var word := RegEx.create_from_string("\"([a-z_0-9]+)(%d)?\"")
	for file in DirAccess.get_files_at("res://scripts"):
		if not file.ends_with(".gd"):
			continue
		for call in finder.search_all(FileAccess.get_file_as_string("res://scripts/" + file)):
			for w in word.search_all(call.get_string(1)):
				names[w.get_string(1) + ("1" if w.get_string(2) else "")] = true
	for what: String in RocketModels.SOUND.values() + load("res://scripts/main.gd").CARD_SOUNDS + Sound.ALARMS + Sound.WHISPERS + Sound.BATTLE.keys():
		names[what] = true
	var missing := names.keys().filter(func(n: String) -> bool: return not ResourceLoader.exists("res://audio/%s.wav" % n))
	_check(names.size() > 25 and missing.is_empty(), "all %d sounds exist %s" % [names.size(), missing])
	for what: String in names:
		if not what in Sound.ALARMS:
			Sound.play(what)
	_check(_playing(sound) <= Sound.MOST, "never more than %d sounds at once" % Sound.MOST)
	var before := _playing(sound)
	Sound.play("big_boom")
	_check(_playing(sound) == before + 1, "an important sound is still heard")
	Sound.play("big_boom")
	_check(_playing(sound) == before + 1, "the same sound twice at once plays once")
	sound.effects_on = false
	Sound.play("win")
	_check(_playing(sound) == before + 1, "nothing plays when the sound is off")
	for player: AudioStreamPlayer in sound.get_children():
		player.stop()
	await create_timer(0.3).timeout
	sound.free()
	print("FAILED" if failures else "ALL OK")
	quit(1 if failures else 0)


func _playing(sound: Sound) -> int:
	return sound._voices.filter(func(v: AudioStreamPlayer) -> bool: return v.playing).size()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
	print("  %s  %s" % ["ok  " if ok else "FAIL", message])

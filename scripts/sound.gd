class_name Sound
extends Node
## Sound effects, music and vibration. Never too much at once: what matters is always heard,
## and the noise of battle steps back for it. Keeps playing when a new match is loaded.

const SETTINGS := "user://settings.cfg"
## At most this many effects sound together. The rest would only be noise.
const MOST := 8
## What always has to be heard: everything else steps back for it.
const ALARMS := ["quake", "siren", "shatter", "big_boom", "nuke_hit", "win", "lose", "upgrade_big"]
## Small talk: only when it is quiet.
const WHISPERS := ["hammer", "mumble_1", "mumble_2", "mumble_3", "mumble_4"]
## The noise of battle, with the least time between two of the same, in milliseconds.
const BATTLE := {"rocket": 130, "rocket_fast": 130, "rocket_guided": 130, "rocket_heavy": 260, "explosion": 130,
	"shield_hit": 120, "incoming": 900, "aah_1": 900, "aah_2": 900, "aah_3": 900}
const MUSIC_VOLUME := -13.0

static var me: Sound

var effects_on := true
var music_on := true

var _voices: Array[AudioStreamPlayer] = []
var _music := AudioStreamPlayer.new()
var _drums := AudioStreamPlayer.new()
var _drum_level := 0.0
var _hurry := 0.0
var _streams := {}
var _last := {}
## 1 right after an alarm, then slowly back to 0.
var _hush := 0.0


## Starts the sound once. A test without a screen stays silent.
static func begin(tree: SceneTree) -> void:
	if me == null and DisplayServer.get_name() != "headless":
		me = Sound.new()
		tree.root.add_child.call_deferred(me)


func _ready() -> void:
	me = self
	var file := ConfigFile.new()
	if file.load(SETTINGS) == OK:
		effects_on = file.get_value("sound", "effects", true)
		music_on = file.get_value("sound", "music", true)
	for i in MOST + 4:
		var v := AudioStreamPlayer.new()
		add_child(v)
		_voices.append(v)
	_loop(_music, preload("res://audio/music.wav"))
	_loop(_drums, preload("res://audio/drums.wav"))
	_drums.volume_db = -60.0
	_apply()


func _process(delta: float) -> void:
	_hush = maxf(0.0, _hush - delta * 0.4)
	_drum_level = move_toward(_drum_level, _hurry, delta * 0.7)
	_music.volume_db = MUSIC_VOLUME - 7.0 * _hush
	_music.pitch_scale = 1.0 + 0.12 * _drum_level
	_drums.pitch_scale = _music.pitch_scale
	_drums.volume_db = linear_to_db(maxf(0.001, _drum_level)) - 12.0 - 5.0 * _hush
	var wanted := music_on and _drum_level > 0.01
	if wanted != _drums.playing:
		if wanted:
			_drums.play()
		else:
			_drums.stop()


func _loop(player: AudioStreamPlayer, tune: AudioStreamWAV) -> void:
	tune.loop_mode = AudioStreamWAV.LOOP_FORWARD
	tune.loop_end = int(tune.get_length() * tune.mix_rate)
	player.stream = tune
	add_child(player)


func _apply() -> void:
	if music_on and not _music.playing:
		_music.play()
	elif not music_on:
		_music.stop()


static func is_on(which: String) -> bool:
	return me == null or me.get(which + "_on")


## which = "effects" or "music".
static func toggle(which: String) -> void:
	if me == null:
		return
	me.set(which + "_on", not is_on(which))
	me._apply()
	var file := ConfigFile.new()
	file.set_value("sound", "effects", me.effects_on)
	file.set_value("sound", "music", me.music_on)
	file.save(SETTINGS)


## The last minute: drums, and the music goes faster.
static func hurry(on: bool) -> void:
	if me:
		me._hurry = 1.0 if on else 0.0


static func play(what: String, volume := 0.0, pitch := 1.0) -> void:
	if me and me.effects_on:
		me._play(what, volume, pitch)


## Works on Android. Browsers on an iPhone do not allow it.
static func buzz(milliseconds: int) -> void:
	if me and me.effects_on:
		Input.vibrate_handheld(milliseconds)


func _play(what: String, volume: float, pitch: float) -> void:
	# The same sound many times at once is only noise.
	var now := Time.get_ticks_msec()
	if now - _last.get(what, -10000) < BATTLE.get(what, 70):
		return
	var alarm := what in ALARMS
	var playing := _voices.filter(func(v: AudioStreamPlayer) -> bool: return v.playing)
	var busy := playing.size()
	if what in WHISPERS:
		if busy > 2 or _hush > 0.2:
			return
	elif BATTLE.has(what):
		if busy >= MOST - 2:
			return
		volume -= 1.3 * maxi(0, busy - 2) + 7.0 * _hush
	elif busy >= MOST and not alarm:
		return
	_last[what] = now
	if not _streams.has(what):
		_streams[what] = load("res://audio/%s.wav" % what)
	if alarm:
		_hush = 1.0
		for v: AudioStreamPlayer in playing:
			if not v.get_meta("alarm", false):
				v.volume_db -= 9.0
	for v in _voices:
		if not v.playing:
			v.stream = _streams[what]
			v.set_meta("alarm", alarm)
			v.volume_db = volume - 5.0
			v.pitch_scale = randf_range(0.94, 1.06) * pitch
			v.play()
			return

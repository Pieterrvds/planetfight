extends SceneTree
## Plays complete matches without graphics and checks rules and balance.
## Run: godot --headless --path . -s tests/balance_test.gd -- quick 2
## Styles: quick, casual, idle. Opponents: 0, 1, 2. Leave one out to play them all.

const STEP := 0.1
const LONGEST := Balance.MATCH_TIME + Balance.OVERTIME + 1.0

const MIX := {Balance.Kind.CANNON: 1.6, Balance.Kind.SOLAR: 1.0, Balance.Kind.HOUSE: 0.7}
## "quick" reacts fast and aims well, "casual" thinks and aims slowly, "idle" does nothing.
const STYLES := {
	"quick": {"think": Vector2(0.4, 1.5), "fire": Vector2(0.3, 1.2), "react": Vector2(0.6, 1.4),
		"shield": 0.8, "smart": 0.8, "rift": 0.8, "matches": 40,
		"volley": 1, "mix": MIX},
	"casual": {"think": Vector2(2.5, 6.0), "fire": Vector2(1.5, 5.0), "react": Vector2(1.2, 2.6),
		"shield": 0.35, "smart": 0.4, "rift": 0.4, "matches": 40,
		"volley": 1, "mix": MIX},
	"idle": {"matches": 4},
}

## The least and the largest share of matches each style should win, against each opponent.
const WANTED := {
	"quick": [[0.85, 1.0], [0.65, 1.0], [0.4, 0.8]],
	"casual": [[0.5, 0.85], [0.25, 0.6], [0.0, 0.35]],
	"idle": [[0.0, 0.0], [0.0, 0.0], [0.0, 0.0]],
}

var failures := 0


func _initialize() -> void:
	var chosen := OS.get_cmdline_user_args()
	var styles := STYLES.keys().filter(func(s: String) -> bool: return s in chosen)
	var foes := range(Opponents.ALL.size()).filter(func(i: int) -> bool: return str(i) in chosen)
	for style: String in styles if not styles.is_empty() else STYLES.keys():
		for foe: int in foes if not foes.is_empty() else range(Opponents.ALL.size()):
			await _series(style, foe)
	print("FAILED" if failures else "ALL OK")
	quit(1 if failures else 0)


func _series(style: String, foe: int) -> void:
	var matches: int = STYLES[style].matches
	var wins := 0
	var draws := 0
	var sum := {"time": 0.0, "leads": 0, "overtime": 0, "wrecked": 0, "supers": 0, "enemy_supers": 0, "super_wins": 0, "comebacks": 0, "own": 0.0, "enemy": 0.0}
	for i in matches:
		var r: Dictionary = await _match(i + 1, style, foe)
		wins += 1 if r.result > 0 else 0
		draws += 1 if r.result == 0 else 0
		for key: String in sum:
			sum[key] += r[key]
	print("%-7s - %-13s wins %d, draws %d of %d | %.1f min | lead changes %.1f | overtime %d | destroyed early %d | health left %.0f - %.0f"
		% [style, Opponents.ALL[foe].name, wins, draws, matches, sum.time / matches / 60.0, float(sum.leads) / matches,
		sum.overtime, sum.wrecked, sum.own / matches, sum.enemy / matches])
	print("        super shots: you %d, enemy %d | the one with the super shot won %d | came from behind with it %d"
		% [sum.supers, sum.enemy_supers, sum.super_wins, sum.comebacks])
	var share := float(wins) / matches
	var wanted: Array = WANTED[style][foe]
	_check(share >= wanted[0] and share <= wanted[1], "a %s player should win %d to %d%% against %s"
		% [style, wanted[0] * 100, wanted[1] * 100, Opponents.ALL[foe].name])


func _match(number: int, style: String, foe: int) -> Dictionary:
	var script: GDScript = load("res://scripts/main.gd")
	script.fixed_seed = number
	script.skip_title = true
	script.opponent = foe
	var game: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	_check(game.player.terrain.slots.size() == PlanetTerrain.SLOT_COUNT, "planet %d has too few spots" % number)
	var stand_in: Bot = null
	if style != "idle":
		stand_in = Bot.new(game.player, game.enemy, STYLES[style])
		# A real player can only aim at the side of the enemy planet that faces the camera.
		stand_in.view = Vector3.BACK
	var time := 0.0
	var leader := 0
	var leads := 0
	var super_side := 0
	var super_was_behind := false
	while game.state == 1 and time < LONGEST + 10.0:
		game.step(STEP)
		time += STEP
		if super_side == 0 and is_instance_valid(game.rift) and game.rift.super_owner != null:
			super_side = 1 if game.rift.super_owner == game.player else -1
			super_was_behind = signf(game.player.hp - game.enemy.hp) == -super_side
		if stand_in != null and game.state == 1:
			stand_in.rift = game.rift
			var target := stand_in.tick(STEP, game.incoming(game.player))
			if target != Vector3.ZERO:
				game.player_fire(target)
		for p: Planet in [game.player, game.enemy]:
			_check(p.energy >= 0.0 and p.energy <= Balance.MAX_ENERGY, "energy out of range")
		var ahead := int(signf(game.player.hp - game.enemy.hp))
		if ahead != 0 and ahead != leader:
			leads += 1 if leader != 0 else 0
			leader = ahead
	_check(game.state == 2 and time <= LONGEST, "match %d (%s) lasted too long" % [number, style])
	var own: float = game.player.hp
	var enemy: float = game.enemy.hp
	var over: int = 1 if game.overtime else 0
	game.queue_free()
	await process_frame
	var super_won := super_side != 0 and signi(roundi((own - enemy) * 10.0)) == super_side
	return {"supers": 1 if super_side > 0 else 0, "enemy_supers": 1 if super_side < 0 else 0,
		"super_wins": 1 if super_won else 0, "comebacks": 1 if super_won and super_was_behind else 0,
		"result": signi(roundi((own - enemy) * 10.0)), "time": time, "leads": leads, "overtime": over,
		"wrecked": 1 if minf(own, enemy) <= 0.0 else 0, "own": own, "enemy": enemy}


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("  problem: ", message)

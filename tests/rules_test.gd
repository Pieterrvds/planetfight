extends SceneTree
## Checks each rule on its own, and the touch controls with real touches.
## Run: godot --headless --path . -s tests/rules_test.gd

var failures := 0
var game: Node3D


func _initialize() -> void:
	root.size = Vector2i(720, 1280)
	await _fresh()
	_energy_rules()
	await _fresh()
	_hit_rules()
	await _fresh()
	_clock_rules()
	await _fresh()
	await _touch_rules()
	print("FAILED" if failures else "ALL OK")
	quit(1 if failures else 0)


func _fresh() -> void:
	if game != null:
		game.queue_free()
		await process_frame
	var script: GDScript = load("res://scripts/main.gd")
	script.fixed_seed = 3
	script.skip_title = true
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	# The bot sits this one out.
	game.bot._build_wait = INF


func _energy_rules() -> void:
	var p: Planet = game.player
	for i in 400:
		p.tick(0.1)
	_check(p.energy == Balance.MAX_ENERGY, "energy fills up by itself and stops at the maximum")
	var slot := p.free_slots()[0]
	_check(p.start_building(Balance.Kind.CANNON, slot), "a cannon can be built")
	_check(p.energy == Balance.MAX_ENERGY - 5.0, "a cannon costs 5 energy")
	_check(not p.start_building(Balance.Kind.SOLAR, slot), "one building per spot")
	p.energy = 1.0
	_check(not p.start_building(Balance.Kind.HOUSE, p.free_slots()[0]), "no building without energy")
	_check(not p.raise_shield(Vector3.UP), "no shield without energy")
	for i in 300:
		p.tick(0.1)
	_check(p.loaded_cannons().size() == 1, "people finish the cannon by themselves")
	p.energy = 5.0
	_check(p.fire().size() == 1 and p.energy == 4.0, "a shot costs 1 energy")
	_check(p.fire().is_empty(), "a cannon has to reload")


func _hit_rules() -> void:
	var p: Planet = game.enemy
	var house := p.buildings[0]
	p.take_hit(house.dir)
	_check(house.knocked_out and not house.is_built(), "a hit knocks out a building")
	_check(p.hp == Balance.PLANET_HP, "a building takes the blow for the planet")
	_check(p.count(Balance.Kind.HOUSE) == 0, "a knocked out house does not count")
	p.take_hit(house.dir)
	_check(p.hp == Balance.PLANET_HP - Balance.SHOT_DAMAGE, "a second hit on the same spot costs health")
	for i in 400:
		p.tick(0.1)
	_check(house.is_built() and not house.knocked_out, "people repair the building")
	p.energy = 5.0
	var hp := p.hp
	_check(p.raise_shield(-house.dir) and p.energy == 3.0, "a shield costs 2 energy")
	p.take_hit(-house.dir)
	_check(p.hp == hp, "a shield stops a shot")
	for i in Balance.SHIELD_SHOTS:
		p.take_hit(-house.dir)
	_check(p.hp == hp - Balance.SHOT_DAMAGE, "a shield bursts when it is used up")
	hp = p.hp
	p.energy = 5.0
	p.raise_shield(-house.dir)
	for i in 50:
		p.tick(0.1)
	p.take_hit(-house.dir)
	_check(p.hp < hp, "a shield runs out")


func _clock_rules() -> void:
	while not game.overtime and game.time_left > 0.0:
		game.step(0.1)
	_check(game.overtime and game.state == 1, "an equal match goes into overtime")
	_check(is_equal_approx(game.time_left, Balance.OVERTIME), "overtime lasts a minute")
	game.enemy.take_hit(-game.enemy.buildings[0].dir)
	game.step(0.1)
	_check(game.state == 2 and game.enemy.visible == false, "the first hit in overtime decides")


func _touch_rules() -> void:
	game.set_process(true)
	# Build a cannon by tapping its card and a ring.
	game.player.energy = 10.0
	game.choose_card(Balance.Kind.CANNON)
	await _frames(3)
	var slot := -1
	for i: int in game.player.free_slots():
		if game.slot_visible(i) and game.slot_screen_position(i).y < 950.0 and game.slot_screen_position(i).x < 680.0:
			slot = i
	_check(slot >= 0, "a building spot is in view")
	await _tap(game.slot_screen_position(slot))
	_check(game.player.count(Balance.Kind.CANNON, false) == 1, "tapping a ring builds")
	var cannon: Building = game.player.buildings[1]
	cannon.work(1000.0)
	# Drag from the fire button to the enemy planet and let go.
	var button: Vector2 = game.hud._fire.get_global_rect().get_center()
	await _touch(button, true)
	_check(game._aim_finger == 0, "pressing fire starts aiming")
	await _drag(Vector2(360, 700))
	await create_timer(0.5).timeout
	_check(game.aim != Vector3.ZERO, "dragging over the enemy planet aims")
	var target: Vector3 = game.aim
	await _touch(Vector2(360, 700), false)
	_check(game.shots.size() == 1, "letting go fires")
	if game.shots.size() == 1:
		_check(game.shots[0].target_dir.angle_to(target) < 0.05, "the shot goes where you aimed")
	# Letting go next to the planet cancels.
	cannon.reload = 0.0
	await create_timer(0.4).timeout
	await _touch(button, true)
	await _drag(Vector2(20, 1100))
	await create_timer(0.4).timeout
	await _touch(Vector2(20, 1100), false)
	_check(game.shots.size() == 1 and cannon.is_loaded(), "letting go next to the planet cancels")
	# An incoming shot at the far side: the shield card turns it towards you.
	await create_timer(0.4).timeout
	var far: Vector3 = (game.player.global_basis.inverse() * Vector3(0.2, 0.1, -1)).normalized()
	game.enemy._add_building(Balance.Kind.CANNON, game.enemy.free_slots()[0]).work(1000.0)
	game._launch(game.enemy, game.player, far)
	game.choose_card(Balance.SHIELD)
	await create_timer(0.9).timeout
	var world: Vector3 = game.player.global_basis * far
	_check(world.z > 0.7, "the shield card turns the threatened spot towards you")
	await _tap(game.camera.unproject_position(game.player.to_global(far * 3.1)))
	_check(game.player.is_shielded(far), "tapping raises a shield there")
	var hp: float = game.player.hp
	await create_timer(2.6).timeout
	_check(game.incoming(game.player).is_empty() and game.player.hp == hp, "the shield stops the shot")


func _tap(at: Vector2) -> void:
	await _touch(at, true)
	await _touch(at, false)


func _touch(at: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = at
	e.pressed = pressed
	root.push_input(e, true)
	await _frames(2)


func _drag(to: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.position = to
	root.push_input(e, true)
	await _frames(2)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
	print("  %s  %s" % ["ok  " if ok else "FAIL", message])

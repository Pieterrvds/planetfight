class_name Hud
extends CanvasLayer
## Everything drawn on top of the game: health, the clock, energy, cards and menus.

signal card_pressed(card: int)
signal again_pressed
signal title_pressed
signal opponent_pressed(who: int)

const FONT := preload("res://fonts/LilitaOne-Regular.ttf")
const INK := Color("170d33")
const PANEL := Color(0.09, 0.05, 0.2, 0.82)
const CREAM := Color("fff4dc")
const GOLD := Color("ffcf3f")
const RED := Color("ff5470")
const GREEN := Color("6fdc5a")

var _root := Control.new()
var _game := Control.new()
var _menu := Control.new()
var _bars := {}
var _healths := {}
var _names := {}
var _clock: Label
var _energy: EnergyBar
var _cards := {}
var _fire: Button
var _fire_count: Label
var _fire_word: Label
var _fire_super := false
var _banner: Label
var _banner_move: Tween
var _message: Label
var _message_time := 0.0
var _explained := -1
var _alarm := _style(Color("8a2b52"), 26, 7, RED)


func _ready() -> void:
	var theme := Theme.new()
	theme.default_font = FONT
	theme.default_font_size = 28
	_root.theme = theme
	for c: Control in [_root, _game, _menu]:
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.add_child(_game)
	_root.add_child(_menu)
	_build_top()
	_build_bottom()
	_build_switches()
	_keep_clear_of_notch()
	get_viewport().size_changed.connect(_keep_clear_of_notch)


func _process(delta: float) -> void:
	_message_time -= delta
	_message.modulate.a = clampf(_message_time * 2.0, 0.0, 1.0)


# --- Called by the game ---

func refresh(game: Node3D) -> void:
	var player: Planet = game.player
	var enemy: Planet = game.enemy
	var placing: int = game.placing
	var threatened: bool = game.incoming(player).any(func(s: Shot) -> bool:
		return not player.is_shielded(s.target_dir))
	_bars.player.value = lerpf(_bars.player.value, player.hp, 0.15)
	_bars.enemy.value = lerpf(_bars.enemy.value, enemy.hp, 0.15)
	_healths.player.text = "%d" % ceili(player.hp)
	_healths.enemy.text = "%d" % ceili(enemy.hp)
	var seconds := ceili(game.time_left)
	_clock.text = "%d:%02d" % [seconds / 60, seconds % 60]
	var hurry: bool = game.is_rush()
	_energy.rush = hurry
	_clock.add_theme_color_override("font_color", (RED if seconds <= 10 else GOLD) if hurry else CREAM)
	_energy.show_amount(player.energy, Balance.card(placing).cost if placing >= 0 else 0)
	for kind: int in _cards:
		var card: Dictionary = _cards[kind]
		var ok := player.can_afford(kind)
		card.cost.modulate = Color.WHITE if ok else RED
		card.button.modulate = Color.WHITE if ok or placing == kind else Color(0.62, 0.6, 0.72)
		var look: StyleBox = card.on if placing == kind else card.off
		if kind == Balance.SHIELD and threatened and placing != kind and fmod(game.time_left, 0.4) < 0.25:
			look = _alarm
		card.button.add_theme_stylebox_override("normal", look)
		card.button.add_theme_stylebox_override("hover", look)
	var total := player.count(Balance.Kind.CANNON)
	var loaded := player.loaded_cannons().size()
	var has_super: bool = game.has_super(player)
	if has_super != _fire_super:
		_fire_super = has_super
		_style_button(_fire, Color("f2a81d") if has_super else RED, 95)
		_fire_word.text = "SUPER" if has_super else "FIRE"
		_fire_word.add_theme_font_size_override("font_size", 46 if has_super else 52)
	var ready := has_super or (loaded > 0 and player.energy >= Balance.SHOT_ENERGY)
	_fire.modulate = Color.WHITE if ready else Color(0.55, 0.52, 0.65)
	_fire_count.text = "drag to aim" if ready else ("%d of %d ready" % [loaded, total] if total > 0 else "no cannon")
	if game.aim == Rift.TARGET:
		say("Let go to shoot the crystal", GOLD)
	elif game.aim != Vector3.ZERO and has_super:
		say("Let go to fire the super shot", GOLD)
	elif game.aim != Vector3.ZERO:
		var victim := enemy.building_at(game.aim)
		if enemy.is_shielded(game.aim):
			say("Shielded! Pick another spot", RED)
		elif victim != null:
			say("Let go to knock out the %s" % Balance.BUILDINGS[victim.kind].noun, GOLD)
		else:
			say("Let go to damage the planet", GOLD)
	elif placing >= 0 and placing != _explained:
		var info := Balance.card(placing)
		var how := "Tap your planet to raise it" if placing == Balance.SHIELD else "Tap a yellow ring to build it"
		say("%s: %s\n%s" % [info.name, info.info, how], GOLD)
	_explained = placing


## Not enough energy yet for the chosen card.
func say_wait(card: int) -> void:
	var info := Balance.card(card)
	say("%s needs %d energy. Wait a moment" % [info.name, info.cost], RED)


func on_fire_button(at: Vector2) -> bool:
	return _game.visible and _fire.get_global_rect().has_point(at)


func say(text: String, color := CREAM) -> void:
	_message.text = text
	_message.add_theme_color_override("font_color", color)
	_message_time = 2.6


## Big words across the screen for the moments that matter.
func banner(text: String, color: Color) -> void:
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	_banner.pivot_offset = _banner.size * 0.5
	_banner.scale = Vector2.ONE * 0.4
	_banner.modulate.a = 1.0
	if _banner_move:
		_banner_move.kill()
	_banner_move = create_tween()
	_banner_move.tween_property(_banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_move.tween_interval(1.1)
	_banner_move.tween_property(_banner, "modulate:a", 0.0, 0.35)


func show_title() -> void:
	_game.hide()
	var box := _open_menu("PLANET\nFIGHT", GOLD, "Pick your opponent")
	var line := _row(box, 14)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	for who in Opponents.ALL.size():
		line.add_child(_build_opponent(who))


func show_game(foe: Dictionary) -> void:
	_menu.hide()
	_game.show()
	_names.enemy.text = foe.name


func show_end(result: int, own_hp: float, enemy_hp: float, who: int) -> void:
	_message_time = 0.0
	await get_tree().create_timer(2.2).timeout
	_game.hide()
	Sound.play("win" if result > 0 else "lose")
	var foe: Dictionary = Opponents.ALL[who]
	var score := "%d against %d." % [ceili(own_hp), ceili(enemy_hp)]
	var next := result > 0 and who + 1 < Opponents.ALL.size()
	var box: VBoxContainer
	if result > 0:
		box = _open_menu("YOU\nWIN!", GREEN, "%s\n%s" % [score, foe.loses])
	elif result == 0:
		box = _open_menu("DRAW", GOLD, score + "\nBoth realities survive. For now.")
	else:
		box = _open_menu("PLANET\nLOST", RED, "%s\n%s" % [score, foe.wins])
	if next:
		_big_button(box, "NEXT: " + Opponents.ALL[who + 1].name.to_upper(), 40, Color("f2a81d"), opponent_pressed.emit.bind(who + 1))
	else:
		_big_button(box, "PLAY AGAIN", 54, Color("f2a81d"), again_pressed.emit)
	var line := _row(box, 14)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	if next:
		_big_button(line, "PLAY AGAIN", 32, Color("5b3fb8"), again_pressed.emit)
	_big_button(line, "OPPONENTS", 32, Color("5b3fb8"), title_pressed.emit)


# --- Layout ---

func _build_top() -> void:
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	box.offset_left = 20
	box.offset_right = -20
	box.offset_top = 18
	box.add_theme_constant_override("separation", 12)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game.add_child(box)

	var health := _row(box, 14)
	_bars.player = _health_bar(health, "YOU", GREEN, false)
	_clock = _label(health, "3:00", 44, CREAM)
	_clock.custom_minimum_size.x = 104
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bars.enemy = _health_bar(health, "ENEMY", RED, true)

	_message = _label(box, "", 30, CREAM)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


	_banner = _label(_game, "", 92, GOLD)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_banner.offset_bottom = -260
	_banner.add_theme_constant_override("outline_size", 26)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.modulate.a = 0.0


func _build_bottom() -> void:
	var line := _row(_game, 10)
	line.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	line.offset_left = 20
	line.offset_right = -20
	line.offset_top = -212
	line.offset_bottom = -22
	line.grow_vertical = Control.GROW_DIRECTION_BEGIN
	for card: int in [Balance.Kind.HOUSE, Balance.Kind.SOLAR, Balance.Kind.CANNON, Balance.SHIELD]:
		line.add_child(_build_card(card))

	_energy = EnergyBar.new()
	_energy.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_energy.offset_left = 20
	_energy.offset_right = -20
	_energy.offset_top = -270
	_energy.offset_bottom = -224
	_game.add_child(_energy)

	_fire = Button.new()
	_fire.custom_minimum_size = Vector2(184, 190)
	_fire.size_flags_horizontal = Control.SIZE_SHRINK_END
	_fire.focus_mode = Control.FOCUS_NONE
	_style_button(_fire, RED, 95)
	line.add_child(_fire)
	var words := VBoxContainer.new()
	words.set_anchors_preset(Control.PRESET_FULL_RECT)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", -2)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fire.add_child(words)
	_fire_word = _label(words, "FIRE", 52, CREAM)
	_fire_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fire_count = _label(words, "", 22, CREAM)
	_fire_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _build_card(kind: int) -> Button:
	var info := Balance.card(kind)
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 190)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	var off := _style(Color("33246b"), 26, 5, Color("5a45a8"))
	var on := _style(Color("5b3fb8"), 26, 7, GOLD)
	for s in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(s, on if s == "pressed" else off)
	button.pressed.connect(func() -> void: card_pressed.emit(kind))

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_top = 8
	box.offset_bottom = -10
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(box)
	var picture := TextureRect.new()
	picture.texture = _photo(kind)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(picture)
	_label(box, info.name, 25, CREAM).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var price := _row(box, 6)
	price.alignment = BoxContainer.ALIGNMENT_CENTER
	price.add_child(Icon.new("energy", 26))
	var cost := _label(price, str(info.cost), 26, CREAM)
	_cards[kind] = {"button": button, "cost": cost, "on": on, "off": off}
	return button


## Takes one picture of the real 3D model to use on its button.
func _photo(kind: int) -> ViewportTexture:
	var model := MeshInstance3D.new()
	model.mesh = Models.building(kind, Reality.EARTH)
	if kind == Balance.Kind.CANNON:
		var turret := MeshInstance3D.new()
		turret.mesh = Models.cannon_turret(Reality.EARTH)
		turret.rotation.y = deg_to_rad(-70)
		model.add_child(turret)
	model.rotation.y = deg_to_rad(28)
	return _shoot(model, Vector3(0, 1.5, 2.6), Vector3(0, 0.3, 0))


## The face of an opponent.
func _portrait(who: int) -> ViewportTexture:
	var model := MeshInstance3D.new()
	model.mesh = PeopleModels.leader(who, Opponents.ALL[who].skin)
	model.scale = Vector3.ONE * 5.0
	model.rotation.y = PI - 0.3
	return _shoot(model, Vector3(0, 1.1, 1.5 if who < 2 else 1.75), Vector3(0, 1.03 if who < 2 else 1.14, 0))


func _shoot(model: Node3D, from: Vector3, towards: Vector3) -> ViewportTexture:
	var studio := SubViewport.new()
	studio.size = Vector2i(320, 320)
	studio.own_world_3d = true
	studio.transparent_bg = true
	studio.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(studio)
	studio.add_child(model)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	studio.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 30
	studio.add_child(cam)
	cam.position = from
	cam.basis = Basis.looking_at(towards - from)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.78, 1.0)
	env.ambient_light_energy = 0.6
	cam.environment = env
	return studio.get_texture()


func _build_opponent(who: int) -> Button:
	var foe: Dictionary = Opponents.ALL[who]
	var button := Button.new()
	button.custom_minimum_size = Vector2(218, 390)
	button.focus_mode = Control.FOCUS_NONE
	_style_button(button, foe.color.darkened(0.25), 30)
	button.pressed.connect(func() -> void:
		Sound.play("click")
		opponent_pressed.emit(who))
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_top = 10
	box.offset_bottom = -26
	box.add_theme_constant_override("separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(box)
	var picture := TextureRect.new()
	picture.texture = _portrait(who)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(picture)
	var title := _label(box, foe.name.replace(" ", "\n"), 38, CREAM)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_constant_override("line_spacing", -8)
	_label(box, foe.role, 26, GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var stars := _row(box, 4)
	stars.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in 3:
		var star := Icon.new("star", 34)
		star.modulate = Color.WHITE if i < foe.stars else Color(0.12, 0.08, 0.25, 0.6)
		stars.add_child(star)
	return button


## Small buttons to turn the sound effects and the music on and off. Always there.
func _build_switches() -> void:
	var column := VBoxContainer.new()
	column.position = Vector2(16, 150)
	column.add_theme_constant_override("separation", 10)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(column)
	for which: String in ["music", "effects"]:
		var button := Button.new()
		button.custom_minimum_size = Vector2(66, 66)
		button.focus_mode = Control.FOCUS_NONE
		for s in ["normal", "hover", "pressed"]:
			button.add_theme_stylebox_override(s, _style(PANEL, 22, 4, INK))
		column.add_child(button)
		var icon := Icon.new(which, 40)
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon.crossed = not Sound.is_on(which)
		button.add_child(icon)
		button.pressed.connect(func() -> void:
			Sound.toggle(which)
			icon.crossed = not Sound.is_on(which)
			Sound.play("click"))


## Clears the menu and puts a title and a line of text in it. Buttons go in the box it returns.
func _open_menu(title: String, color: Color, text: String) -> VBoxContainer:
	for c in _menu.get_children():
		c.queue_free()
	_menu.show()
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_top = 90
	box.offset_bottom = -60
	box.add_theme_constant_override("separation", 14)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu.add_child(box)
	var head := _label(box, title, 150, color)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_constant_override("outline_size", 34)
	head.add_theme_constant_override("line_spacing", -34)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(gap)
	var line := _label(box, text, 36, CREAM)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_constant_override("outline_size", 14)
	return box


func _big_button(parent: Node, text: String, size: int, color: Color, pressed: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(size * 7.5, size * 2.25)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", size)
	_style_button(button, color, 36, 34)
	for s in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(s, CREAM)
	button.pressed.connect(func() -> void:
		Sound.play("click")
		pressed.call())
	parent.add_child(button)


## Phones have notches and rounded corners. Stay out of them.
func _keep_clear_of_notch() -> void:
	if not OS.has_feature("mobile") or OS.has_feature("web"):
		return
	var screen := Vector2(DisplayServer.window_get_size())
	var safe := DisplayServer.get_display_safe_area()
	var factor := _root.get_viewport_rect().size.y / screen.y
	_root.offset_top = safe.position.y * factor
	_root.offset_bottom = -(screen.y - safe.end.y) * factor


# --- Building blocks ---

func _row(parent: Node, gap: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	return row


func _label(parent: Node, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _health_bar(parent: Node, title: String, color: Color, mirrored: bool) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = Balance.PLANET_HP
	bar.value = Balance.PLANET_HP
	bar.step = 0.01
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 50)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if mirrored:
		bar.fill_mode = ProgressBar.FILL_END_TO_BEGIN
	bar.add_theme_stylebox_override("background", _style(PANEL, 18, 5, INK))
	bar.add_theme_stylebox_override("fill", _style(color, 18, 5, INK))
	parent.add_child(bar)
	var name_label := _label(bar, title, 26, CREAM)
	name_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	name_label.offset_left = 18
	name_label.offset_right = -18
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if mirrored else HORIZONTAL_ALIGNMENT_LEFT
	var number := _label(bar, "", 30, CREAM)
	number.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	number.offset_left = 18
	number.offset_right = -18
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if mirrored else HORIZONTAL_ALIGNMENT_RIGHT
	_healths["enemy" if mirrored else "player"] = number
	_names["enemy" if mirrored else "player"] = name_label
	return bar


func _style(fill: Color, radius: int, border := 0, edge := INK, pad_x := 0, pad_y := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.set_corner_radius_all(radius)
	s.set_border_width_all(border)
	s.border_color = edge
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


## Chunky toy-like button with a thick lower edge.
func _style_button(button: Button, color: Color, radius: int, pad_x := 0) -> void:
	var up := _style(color, radius, 5, color.lightened(0.3), pad_x)
	up.border_width_bottom = 14
	up.border_color = color.darkened(0.4)
	var down := up.duplicate() as StyleBoxFlat
	down.bg_color = color.darkened(0.15)
	down.border_width_bottom = 5
	button.add_theme_stylebox_override("normal", up)
	button.add_theme_stylebox_override("hover", up)
	button.add_theme_stylebox_override("pressed", down)
	button.add_theme_color_override("font_outline_color", INK)
	button.add_theme_constant_override("outline_size", 10)

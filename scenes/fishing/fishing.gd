extends Control
## The core loop, driven by two buttons at the bottom:
##   READY --Cast--> CASTING --> WAITING --> NIBBLE --> BITE --Reel--> REELING --> RESULT
## Cast sends the bobber a random direction and distance.
## Reel: while WAITING it pulls the line back in; during NIBBLE it spooks the fish;
## at BITE it sets the hook; while REELING, hold it to reel (tension rises) and
## let go to ease off (the fish pulls back).
## The equipped rod raises the snap limit and reels faster.
##
## Layers, back to front: Scenery, line, bobber, SceneryFront (bank + rod), HUD.

enum State { READY, CASTING, WAITING, NIBBLE, BITE, REELING, RESULT }

const CatchCardScene := preload("res://scenes/ui/catch_card.tscn")

const BITE_WINDOW := 0.8
const START_PROGRESS := 0.15
const REEL_SPEED := 0.18
const REEL_CLICK_INTERVAL := 0.12
const RETRIEVE_SPEED := 240.0  # px/s when reeling in an empty line
const HALF := Vector2(14, 14)  # bobber box half-size

var state: State = State.READY

# Layout (from Scenery.layout so it matches the art)
var _screen := Vector2.ZERO
var _scale := 1.0
var _shore_y := 0.0
var _far_y := 0.0

# Nodes
var _scenery: Scenery
var _front: SceneryFront
var _line: FishingLine
var _bobber: BobberArt
var _spot_label: Label
var _sub_label: Label
var _money_label: Label
var _luck_label: Label
var _toast: PanelContainer
var _status: Label
var _bait_button: Button
var _cast_button: Button
var _reel_button: Button
var _reel_panel: PanelContainer
var _tension_bar: ProgressBar
var _progress_bar: ProgressBar
var _bobber_tween: Tween

# Round state
var _holding := false
var _timer := 0.0
var _cast_power := 0.0
var _hooked_species := ""
var _nibbles_left := 0
var _tension := 0.0
var _progress := 0.0
var _surge_timer := 0.0
var _click_timer := 0.0
var _rod_limit := 1.0
var _rod_speed := 1.0
var _bobber_rest := Vector2.ZERO
var _shadow := 0.0
var _cast_luck := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen = get_viewport_rect().size
	var L := Scenery.layout(GameState.current_spot, _screen)
	_scale = L["scale"]
	_shore_y = float(L["shore_y"]) - 30.0 * _scale
	_far_y = float(L["horizon"]) + 60.0 * _scale
	_build_ui()
	_set_state(State.READY)


func _exit_tree() -> void:
	Sfx.stop_ambient()


# --- UI ------------------------------------------------------------------

func _build_ui() -> void:
	_scenery = Scenery.new()
	_scenery.spot_id = GameState.current_spot
	add_child(_scenery)
	_scenery.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_line = FishingLine.new()
	add_child(_line)
	_line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_bobber = BobberArt.new()
	add_child(_bobber)

	_front = SceneryFront.new()
	_front.spot_id = GameState.current_spot
	add_child(_front)
	_front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Top-left: where and when
	var info := UI.panel(&"HudPanel")
	add_child(info)
	info.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	info.offset_left = 20.0
	info.offset_right = -230.0
	info.offset_top = 24.0
	var info_box := VBoxContainer.new()
	info_box.add_theme_constant_override("separation", -4)
	info.add_child(info_box)
	_spot_label = UI.label("", 24, Color.WHITE, true)
	_spot_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info_box.add_child(_spot_label)
	_sub_label = UI.label("", 19, Color(0.85, 0.9, 0.95))
	_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info_box.add_child(_sub_label)

	# Top-right: money
	var money := UI.panel(&"HudPanel")
	add_child(money)
	money.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	money.offset_left = -200.0
	money.offset_right = -20.0
	money.offset_top = 24.0
	var money_box := VBoxContainer.new()
	money_box.add_theme_constant_override("separation", -4)
	money.add_child(money_box)
	_money_label = UI.label("", 30, UITheme.GOLD, true)
	money_box.add_child(_money_label)
	_luck_label = UI.label("", 18, UITheme.GREEN, true)
	money_box.add_child(_luck_label)

	# Status toast
	_toast = UI.panel(&"Toast")
	add_child(_toast)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_toast.offset_left = 70.0
	_toast.offset_right = -70.0
	_toast.offset_top = 132.0
	_status = UI.label("", 24, UITheme.INK, true)
	_toast.add_child(_status)

	# Reel meters
	_reel_panel = UI.panel(&"HudPanel")
	add_child(_reel_panel)
	_reel_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_reel_panel.offset_left = 70.0
	_reel_panel.offset_right = -70.0
	_reel_panel.offset_top = 250.0
	var meters := VBoxContainer.new()
	meters.add_theme_constant_override("separation", 6)
	_reel_panel.add_child(meters)
	meters.add_child(UI.label("Reeled in", 20, Color.WHITE, true))
	_progress_bar = _make_bar()
	meters.add_child(_progress_bar)

	# Bottom controls: Map + Bait on a small row, big Cast + Reel below
	var controls := VBoxContainer.new()
	controls.add_theme_constant_override("separation", 14)
	add_child(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	controls.offset_top = -250.0
	controls.offset_bottom = -28.0
	controls.offset_left = 24.0
	controls.offset_right = -24.0

	var small := HBoxContainer.new()
	small.add_theme_constant_override("separation", 14)
	controls.add_child(small)
	var back := UI.button("Map", _on_back, 24, &"SecondaryButton")
	back.custom_minimum_size = Vector2(130, 72)
	small.add_child(back)
	_bait_button = UI.button("", _on_bait_pressed, 22, &"SecondaryButton")
	_bait_button.custom_minimum_size = Vector2(0, 72)
	_bait_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	small.add_child(_bait_button)

	var big := HBoxContainer.new()
	big.add_theme_constant_override("separation", 16)
	controls.add_child(big)
	_cast_button = UI.button("Cast", _on_cast_pressed, 36)
	_cast_button.custom_minimum_size = Vector2(0, 120)
	_cast_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	big.add_child(_cast_button)
	_reel_button = Button.new()
	_reel_button.text = "Reel"
	_reel_button.theme_type_variation = &"ReelButton"
	_reel_button.add_theme_font_size_override("font_size", 36)
	_reel_button.custom_minimum_size = Vector2(0, 120)
	_reel_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reel_button.button_down.connect(_on_reel_down)
	_reel_button.button_up.connect(_on_reel_up)
	big.add_child(_reel_button)
	# Tension meter sits along the bottom of the Reel button
	_tension_bar = _make_bar()
	_tension_bar.custom_minimum_size = Vector2(0, 14)
	_reel_button.add_child(_tension_bar)
	_tension_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_tension_bar.offset_left = 22.0
	_tension_bar.offset_right = -22.0
	_tension_bar.offset_top = -28.0
	_tension_bar.offset_bottom = -14.0


func _make_bar() -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(0, 28)
	b.show_percentage = false
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _show_status(text: String) -> void:
	_status.text = text
	_toast.visible = text != ""


func _update_hud() -> void:
	var spot: Dictionary = GameState.spots[GameState.current_spot]
	_spot_label.text = str(spot["name"])
	_sub_label.text = "%s  ·  %s" % [GameState.clock_text(), GameState.rod()["name"]]
	_money_label.text = "$ %d" % GameState.money
	_luck_label.visible = GameState.luck > 0
	_luck_label.text = "Lucky ×%d · %d left" % [GameState.luck, GameState.luck_casts]
	_bait_button.text = "Bait: %s  ×%d" % [
		GameState.bait_name(GameState.current_bait), GameState.bait_count(GameState.current_bait)]
	_bait_button.disabled = state != State.READY
	_cast_button.disabled = state != State.READY
	_reel_button.disabled = state == State.READY or state == State.CASTING or state == State.RESULT
	match state:
		State.WAITING:
			_reel_button.text = "Hold to reel in"
		State.BITE:
			_reel_button.text = "Hook it!"
		_:
			_reel_button.text = "Reel"
	# Make the Reel button pulse when a fish bites
	if state == State.BITE:
		var pulse := 1.0 + 0.35 * absf(sin(Time.get_ticks_msec() / 80.0))
		_reel_button.modulate = Color(pulse, pulse, pulse)
	elif state == State.REELING and _tension > 0.75:
		# Flash red as the line nears breaking
		var f := absf(sin(Time.get_ticks_msec() / 70.0)) * clampf((_tension - 0.75) * 4.0, 0.0, 1.0)
		_reel_button.modulate = Color.WHITE.lerp(Color(1.6, 0.55, 0.5), f)
	else:
		_reel_button.modulate = Color.WHITE


# --- Input ---------------------------------------------------------------

func _on_cast_pressed() -> void:
	if state == State.READY:
		_cast(randf_range(0.15, 1.0))


func _on_reel_down() -> void:
	match state:
		State.WAITING:
			_holding = true
		State.NIBBLE:
			_finish("Too early. It spooked.", "plop")
		State.BITE:
			_holding = true
			_set_state(State.REELING)
		State.REELING:
			_holding = true


func _on_reel_up() -> void:
	_holding = false


func _on_bait_pressed() -> void:
	GameState.cycle_bait()


func _on_back() -> void:
	Fade.go("res://scenes/map/spot_map.tscn")


# --- Loop ----------------------------------------------------------------

func _process(delta: float) -> void:
	var tod := GameState.time_of_day()
	Sfx.play_ambient("ambient_night" if tod == "dusk" or tod == "night" else "ambient_day")
	_update_hud()
	match state:
		State.WAITING:
			if _holding:
				_retrieve(delta)
				if state != State.WAITING:
					return
			_timer -= delta
			if _timer <= 0.0:
				if _hooked_species == "":
					_finish("Nothing's biting on that bait here.")
				else:
					_nibbles_left = randi_range(1, 3)
					_timer = 0.0
					_set_state(State.NIBBLE)
		State.NIBBLE:
			if _holding:
				_finish("You pulled it away. It spooked.", "plop")
				return
			_timer -= delta
			if _timer <= 0.0:
				if _nibbles_left > 0:
					_nibbles_left -= 1
					_twitch_bobber()
					_timer = randf_range(0.5, 1.1)
				else:
					_timer = BITE_WINDOW
					_set_state(State.BITE)
		State.BITE:
			_timer -= delta
			if _timer <= 0.0:
				_finish("Missed it. Tap Reel when the bobber goes under.")
		State.REELING:
			_update_reel(delta)
	_update_visuals(delta)


## Line, rod bend, bobber tint and the fish shadow.
func _update_visuals(delta: float) -> void:
	var p := Scenery.palette_now()
	_bobber.tint = p["tint"]
	var reeling := state == State.REELING
	_front.rod_bend = lerpf(_front.rod_bend, clampf(_tension, 0.0, 1.0) if reeling else 0.0, 10.0 * delta)

	_line.visible = _bobber.visible
	if _line.visible:
		_line.from = _front.rod_tip()
		_line.to = _bobber_center() + Vector2(0, -12)
		var target_slack := 1.0
		if reeling:
			target_slack = clampf(0.5 - _tension * 0.6, 0.0, 1.0)
		elif state == State.CASTING:
			target_slack = 0.3
		_line.slack = lerpf(_line.slack, target_slack, 8.0 * delta)
		_line.color = Color(1, 1, 1, 0.55) * Color(p["tint"])
		_line.queue_redraw()

	var want := 0.0
	if state == State.NIBBLE or state == State.BITE:
		want = 1.0
	elif state == State.WAITING and _hooked_species != "" and _timer < 1.5:
		want = 0.5
	_shadow = lerpf(_shadow, want, 3.0 * delta)
	_scenery.shadow_alpha = _shadow
	_scenery.shadow_pos = _bobber_center() + Vector2(sin(Time.get_ticks_msec() / 700.0) * 26.0, 30.0) * _scale


func _cast(power: float) -> void:
	if not GameState.use_bait():
		_show_status("Out of bait. Visit the tackle shop.")
		return
	_set_state(State.CASTING)
	Sfx.play("cast")
	_cast_power = power
	# Random direction across the water and the given distance
	var target := Vector2(
		_screen.x * randf_range(0.15, 0.85),
		lerpf(_shore_y - 100.0 * _scale, _far_y, power)) - HALF
	_bobber.position = _front.rod_tip() - HALF
	_bobber.modulate = Color.WHITE
	_bobber.visible = true
	_kill_tween()
	_bobber_tween = create_tween()
	_bobber_tween.tween_property(_bobber, "position", target, 0.55) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_bobber_tween.finished.connect(_on_cast_landed.bind(target))


func _on_cast_landed(target: Vector2) -> void:
	_bobber_rest = target
	Sfx.play("plop")
	_scenery.splash(_bobber_center())
	_cast_luck = GameState.luck
	_hooked_species = FishPicker.pick(
		GameState.current_spot, GameState.current_bait, GameState.time_of_day(), _cast_luck)
	GameState.use_luck_cast()
	var bite_speed := float(GameState.spots[GameState.current_spot].get("bite_speed", 1.0))
	_timer = randf_range(2.0, 6.0) / bite_speed / (1.0 + 0.25 * float(_cast_luck))
	_set_state(State.WAITING)


func _update_reel(delta: float) -> void:
	var fight := float(GameState.species[_hooked_species]["fight"])
	if _holding:
		_progress += REEL_SPEED * _rod_speed * delta
		_tension += (0.22 + fight * 0.5) * delta / _rod_limit
		_click_timer -= delta
		if _click_timer <= 0.0:
			_click_timer = REEL_CLICK_INTERVAL
			Sfx.play("reel_click", -8.0, randf_range(0.95, 1.05))
		_surge_timer -= delta
		if _surge_timer <= 0.0:
			# The fish makes a run.
			_surge_timer = randf_range(0.8, 2.0)
			_tension += fight * 0.3 / _rod_limit
			Sfx.play("drag", -4.0)
			Input.vibrate_handheld(40)
			_scenery.splash(_bobber_center())
	else:
		_tension = maxf(0.0, _tension - 0.7 * delta)
		_progress -= (0.04 + fight * 0.08) * delta

	_tension_bar.value = _tension * 100.0
	_progress_bar.value = _progress * 100.0
	_tension_bar.modulate = Color(1.0, 0.45, 0.35) if _tension > 0.75 else Color.WHITE
	var home := Vector2(_screen.x * 0.5, _shore_y) - HALF
	_bobber.position = _bobber_rest.lerp(home, clampf(_progress, 0.0, 1.0)) \
		+ Vector2(sin(Time.get_ticks_msec() / 90.0) * 3.0 * _tension, 0.0)

	if _tension >= 1.0:
		_break_something()
	elif _progress <= 0.0:
		_finish("It threw the hook and got away.", "plop")
	elif _progress >= 1.0:
		_land_fish()


## Too much tension: the line snaps, or a bought rod may break.
## Harder overshoots (from a fish's surge) make a rod break more likely.
func _break_something() -> void:
	Input.vibrate_handheld(300)
	var chance := 0.15 + clampf((_tension - 1.0) * 2.0, 0.0, 0.5)
	if GameState.current_rod != "cane_pole" and randf() < chance:
		var broken := GameState.break_rod()
		_finish("Crack! Your %s broke.\nBack to the cane pole." % broken, "snap")
	else:
		_finish("Snap! The line broke.\nA stronger rod would help.", "snap")


## Reeling in an empty line: the bobber drifts toward the bank while held.
func _retrieve(delta: float) -> void:
	var home := Vector2(_screen.x * 0.5, _shore_y) - HALF
	_kill_tween()
	_bobber_rest = _bobber_rest.move_toward(home, RETRIEVE_SPEED * _scale * delta)
	_bobber.position = _bobber_rest
	_click_timer -= delta
	if _click_timer <= 0.0:
		_click_timer = REEL_CLICK_INTERVAL
		Sfx.play("reel_click", -10.0, randf_range(0.95, 1.05))
	if _bobber_rest.distance_to(home) < 4.0:
		_finish("Reeled in.")


func _land_fish() -> void:
	Sfx.play("splash")
	_scenery.splash(_bobber_center())
	_set_state(State.RESULT)
	_bobber.visible = false
	var size_cm := FishPicker.roll_size(_hooked_species, _cast_power, _cast_luck)
	var card: CatchCard = CatchCardScene.instantiate()
	add_child(card)
	card.show_catch(_hooked_species, size_cm)
	card.closed.connect(_on_card_closed)


func _on_card_closed(kept: bool) -> void:
	_holding = false
	_set_state(State.READY)
	if not kept:
		_show_status("Lucky streak ×%d for %d casts!" % [GameState.luck, GameState.luck_casts])


func _finish(message: String, sound: String = "") -> void:
	if sound != "":
		Sfx.play(sound)
	_set_state(State.READY)
	_show_status(message + "\nTap Cast to try again.")


func _set_state(new_state: State) -> void:
	state = new_state
	_reel_panel.visible = state == State.REELING
	_tension_bar.visible = state == State.REELING
	match state:
		State.READY:
			_kill_tween()
			_bobber.visible = false
			_tension = 0.0
			_holding = false
			_show_status("Tap Cast")
		State.CASTING:
			_show_status("")
		State.WAITING:
			_show_status("Waiting for a bite…")
		State.NIBBLE:
			_show_status("Something's nibbling… wait for it")
		State.BITE:
			_show_status("BITE! Tap Reel!")
			Sfx.play("bite")
			_scenery.splash(_bobber_center())
			_dip_bobber()
			Input.vibrate_handheld(150)
		State.REELING:
			_kill_tween()
			Sfx.play("hookset")
			var rod := GameState.rod()
			_rod_limit = float(rod.get("tension_limit", 1.0))
			_rod_speed = float(rod.get("reel_speed", 1.0))
			_bobber.modulate = Color.WHITE
			_tension = 0.0
			_progress = START_PROGRESS
			_surge_timer = 0.5
			_click_timer = 0.0
			_show_status("Hold Reel · let go when it's red")
		State.RESULT:
			_show_status("")


# --- Bobber animation ----------------------------------------------------

func _bobber_center() -> Vector2:
	return _bobber.position + HALF


func _twitch_bobber() -> void:
	Sfx.play("nibble", -6.0, randf_range(0.9, 1.1))
	Input.vibrate_handheld(25)
	_scenery.splash(_bobber_center())
	_kill_tween()
	_bobber_tween = create_tween()
	_bobber_tween.tween_property(_bobber, "position:y", _bobber_rest.y + 6.0, 0.08)
	_bobber_tween.tween_property(_bobber, "position:y", _bobber_rest.y, 0.12)


func _dip_bobber() -> void:
	_kill_tween()
	_bobber.modulate = Color(1, 1, 1, 0.35)
	_bobber_tween = create_tween()
	_bobber_tween.tween_property(_bobber, "position:y", _bobber_rest.y + 14.0, 0.1)


func _kill_tween() -> void:
	if _bobber_tween and _bobber_tween.is_valid():
		_bobber_tween.kill()

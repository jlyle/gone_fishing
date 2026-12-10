extends Control
## The core loop:
##   READY --swipe up--> CASTING --> WAITING --> NIBBLE --> BITE --tap--> REELING --> RESULT
## Tap during NIBBLE spooks the fish. Miss the BITE window and it's gone.
## While REELING: hold to reel (tension rises), let go to ease off (fish pulls back).
## The equipped rod raises the snap limit and reels faster.

enum State { READY, CASTING, WAITING, NIBBLE, BITE, REELING, RESULT }

const CatchCardScene := preload("res://scenes/ui/catch_card.tscn")

const MIN_SWIPE := 80.0
const MAX_SWIPE := 700.0
const BITE_WINDOW := 0.8
const START_PROGRESS := 0.15
const REEL_SPEED := 0.18
const REEL_CLICK_INTERVAL := 0.12

var state: State = State.READY

# Layout (computed from screen size so tall phones work)
var _screen := Vector2.ZERO
var _shore_y := 0.0
var _far_y := 0.0

# Nodes
var _scenery: Scenery
var _bobber: BobberArt
var _hud: Label
var _status: Label
var _bait_button: Button
var _reel_box: VBoxContainer
var _tension_bar: ProgressBar
var _progress_bar: ProgressBar
var _bobber_tween: Tween

# Round state
var _press_pos := Vector2.ZERO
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


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen = get_viewport_rect().size
	_shore_y = _screen.y - Scenery.SHORE_HEIGHT - 40.0
	_far_y = _screen.y * 0.28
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

	_bobber = BobberArt.new()
	add_child(_bobber)

	_hud = _outlined(UI.label("", 28))
	add_child(_hud)
	_hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_hud.offset_top = 20.0
	_hud.offset_bottom = 150.0

	_status = _outlined(UI.label("", 34))
	add_child(_status)
	_status.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_status.offset_top = 165.0
	_status.offset_bottom = 285.0
	_status.offset_left = 30.0
	_status.offset_right = -30.0

	_reel_box = VBoxContainer.new()
	_reel_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_reel_box)
	_reel_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_reel_box.offset_top = 295.0
	_reel_box.offset_left = 60.0
	_reel_box.offset_right = -60.0
	_reel_box.add_child(_outlined(UI.label("Tension", 24)))
	_tension_bar = _make_bar()
	_reel_box.add_child(_tension_bar)
	_reel_box.add_child(_outlined(UI.label("Reeled in", 24)))
	_progress_bar = _make_bar()
	_reel_box.add_child(_progress_bar)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 20)
	add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -140.0
	bar.offset_bottom = -30.0
	bar.offset_left = 30.0
	bar.offset_right = -30.0
	var back := UI.button("Map", _on_back, 30)
	back.custom_minimum_size = Vector2(160, 96)
	bar.add_child(back)
	_bait_button = UI.button("", _on_bait_pressed, 28)
	_bait_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(_bait_button)


func _outlined(l: Label) -> Label:
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 8)
	return l


func _make_bar() -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(0, 36)
	b.show_percentage = false
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _update_hud() -> void:
	var spot: Dictionary = GameState.spots[GameState.current_spot]
	_hud.text = "%s\n%s %s    $%d\nRod: %s" % [
		spot["name"], GameState.clock_text(), GameState.time_of_day(), GameState.money,
		GameState.rod()["name"]]
	_bait_button.text = "Bait: %s (x%d)" % [
		GameState.bait_name(GameState.current_bait), GameState.bait_count(GameState.current_bait)]
	_bait_button.disabled = state != State.READY


# --- Input ---------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	# Touches arrive as mouse events (Godot's default "emulate mouse from touch"),
	# so this works the same on desktop and phone.
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if mb.pressed:
		_holding = true
		_press_pos = mb.position
		_on_tap()
	else:
		_holding = false
		_on_release(mb.position)


func _on_tap() -> void:
	match state:
		State.NIBBLE:
			_finish("Too early. It spooked.", "plop")
		State.BITE:
			_set_state(State.REELING)


func _on_release(pos: Vector2) -> void:
	if state != State.READY:
		return
	var swipe_up := _press_pos.y - pos.y
	if swipe_up > MIN_SWIPE:
		_cast(clampf((swipe_up - MIN_SWIPE) / (MAX_SWIPE - MIN_SWIPE), 0.0, 1.0))


func _on_bait_pressed() -> void:
	GameState.cycle_bait()


func _on_back() -> void:
	get_tree().change_scene_to_file("res://scenes/map/spot_map.tscn")


# --- Loop ----------------------------------------------------------------

func _process(delta: float) -> void:
	var tod := GameState.time_of_day()
	Sfx.play_ambient("ambient_night" if tod == "dusk" or tod == "night" else "ambient_day")
	_update_hud()
	match state:
		State.WAITING:
			_timer -= delta
			if _timer <= 0.0:
				if _hooked_species == "":
					_finish("Nothing's biting on that bait here.")
				else:
					_nibbles_left = randi_range(1, 3)
					_timer = 0.0
					_set_state(State.NIBBLE)
		State.NIBBLE:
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
				_finish("Missed it. Tap when the bobber goes under.")
		State.REELING:
			_update_reel(delta)


func _cast(power: float) -> void:
	if not GameState.use_bait():
		_status.text = "Out of bait. Visit the tackle shop."
		return
	_set_state(State.CASTING)
	Sfx.play("cast")
	_cast_power = power
	var target := Vector2(
		_screen.x * 0.5 + randf_range(-80.0, 80.0) - 14.0,
		lerpf(_shore_y - 100.0, _far_y, power))
	_bobber.position = Vector2(_screen.x * 0.5 - 14.0, _shore_y)
	_bobber.modulate = Color.WHITE
	_bobber.visible = true
	_kill_tween()
	_bobber_tween = create_tween()
	_bobber_tween.tween_property(_bobber, "position", target, 0.5) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_bobber_tween.finished.connect(_on_cast_landed.bind(target))


func _on_cast_landed(target: Vector2) -> void:
	_bobber_rest = target
	Sfx.play("plop")
	_scenery.splash(_bobber_center())
	_hooked_species = FishPicker.pick(
		GameState.current_spot, GameState.current_bait, GameState.time_of_day())
	var bite_speed := float(GameState.spots[GameState.current_spot].get("bite_speed", 1.0))
	_timer = randf_range(2.0, 6.0) / bite_speed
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
	else:
		_tension = maxf(0.0, _tension - 0.7 * delta)
		_progress -= (0.04 + fight * 0.08) * delta

	_tension_bar.value = _tension * 100.0
	_progress_bar.value = _progress * 100.0
	_tension_bar.modulate = Color(1, 0.3, 0.3) if _tension > 0.75 else Color.WHITE
	_bobber.position = _bobber_rest.lerp(
		Vector2(_screen.x * 0.5 - 14.0, _shore_y), clampf(_progress, 0.0, 1.0))

	if _tension >= 1.0:
		_finish("Snap! The line broke.\nA stronger rod would help.", "snap")
	elif _progress <= 0.0:
		_finish("It threw the hook and got away.", "plop")
	elif _progress >= 1.0:
		_land_fish()


func _land_fish() -> void:
	Sfx.play("splash")
	_scenery.splash(_bobber_center())
	_set_state(State.RESULT)
	_bobber.visible = false
	var size_cm := FishPicker.roll_size(_hooked_species, _cast_power)
	var card: CatchCard = CatchCardScene.instantiate()
	add_child(card)
	card.show_catch(_hooked_species, size_cm)
	card.closed.connect(_on_card_closed)


func _on_card_closed(_kept: bool) -> void:
	_holding = false
	_set_state(State.READY)


func _finish(message: String, sound: String = "") -> void:
	if sound != "":
		Sfx.play(sound)
	_set_state(State.READY)
	_status.text = message + "\nSwipe up to cast again."


func _set_state(new_state: State) -> void:
	state = new_state
	_reel_box.visible = state == State.REELING
	match state:
		State.READY:
			_kill_tween()
			_bobber.visible = false
			_status.text = "Swipe up to cast.\nLonger swipe = farther cast."
		State.CASTING:
			_status.text = ""
		State.WAITING:
			_status.text = "Waiting..."
		State.NIBBLE:
			_status.text = "Something's nibbling... wait for it."
		State.BITE:
			_status.text = "BITE! Tap now!"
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
			_status.text = "Hold to reel. Let go when tension runs red."
		State.RESULT:
			_status.text = ""


# --- Bobber animation ----------------------------------------------------

func _bobber_center() -> Vector2:
	return _bobber.position + Vector2(14, 14)


func _twitch_bobber() -> void:
	Sfx.play("nibble", -6.0, randf_range(0.9, 1.1))
	Input.vibrate_handheld(25)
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

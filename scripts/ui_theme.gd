class_name UITheme
extends RefCounted
## The game's look: Poppins, warm cream panels, rounded buttons.
## Built in code and applied to the root window by GameState.

const INK := Color(0.141, 0.192, 0.239)          # #24313d
const CREAM := Color(0.984, 0.965, 0.918)        # #fbf6ea
const PAPER := Color(0.949, 0.914, 0.831)        # #f2e9d4
const ORANGE := Color(0.949, 0.584, 0.227)       # #f2953a
const ORANGE_DARK := Color(0.851, 0.478, 0.133)  # #d97a22
const TEAL := Color(0.184, 0.498, 0.561)         # #2f7f8f
const BLUE := Color(0.165, 0.443, 0.859)         # #2a71db (Reel button)
const DISABLED := Color(0.82, 0.8, 0.77)         # solid grey for disabled buttons
const GOLD := Color(1.0, 0.851, 0.4)             # money
const GREEN := Color(0.486, 0.784, 0.416)        # #7cc86a

const FONT_MEDIUM := preload("res://assets/fonts/Poppins-Medium.ttf")
const FONT_BOLD := preload("res://assets/fonts/Poppins-Bold.ttf")


static func box(bg: Color, radius: int = 28, shadow: float = 0.0,
		pad_h: float = 24.0, pad_v: float = 14.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.anti_aliasing = true
	if shadow > 0.0:
		sb.shadow_color = Color(0, 0, 0, shadow)
		sb.shadow_size = 8
		sb.shadow_offset = Vector2(0, 4)
	return sb


static func build() -> Theme:
	var t := Theme.new()
	t.default_font = FONT_MEDIUM
	t.default_font_size = 30
	t.set_color("font_color", "Label", INK)

	# Buttons: orange primary, cream secondary, cream picture cards
	_button(t, "Button", ORANGE, Color.WHITE, 30)
	t.set_type_variation("SecondaryButton", "Button")
	_button(t, "SecondaryButton", CREAM, INK, 30)
	t.set_type_variation("ReelButton", "Button")
	_button(t, "ReelButton", BLUE, Color.WHITE, 30)
	t.set_type_variation("CardButton", "Button")
	_button(t, "CardButton", CREAM, INK, 28)
	# Locked cards stay solid so the scenery doesn't show through
	t.set_stylebox("disabled", "CardButton", box(CREAM.darkened(0.12), 28, 0.1, 28, 16))

	# Panels
	t.set_stylebox("panel", "PanelContainer", box(CREAM, 32, 0.25, 32, 28))
	t.set_type_variation("HudPanel", "PanelContainer")
	t.set_stylebox("panel", "HudPanel", box(Color(0.07, 0.1, 0.16, 0.55), 22, 0.0, 22, 10))
	t.set_type_variation("Toast", "PanelContainer")
	t.set_stylebox("panel", "Toast", box(Color(1, 1, 1, 0.9), 32, 0.15, 28, 12))
	t.set_type_variation("RowPanel", "PanelContainer")
	t.set_stylebox("panel", "RowPanel", box(Color(1, 1, 1, 0.72), 22, 0.08, 20, 14))

	# Progress bars
	t.set_stylebox("background", "ProgressBar", box(Color(0, 0, 0, 0.35), 14, 0.0, 0.0, 0.0))
	t.set_stylebox("fill", "ProgressBar", box(GREEN, 14, 0.0, 0.0, 0.0))

	# Slim scrollbars
	var grab := box(Color(0, 0, 0, 0.22), 6, 0.0, 4.0, 4.0)
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(state, "VScrollBar", grab)
	t.set_stylebox("scroll", "VScrollBar", StyleBoxEmpty.new())

	var sep := StyleBoxLine.new()
	sep.color = Color(INK, 0.12)
	sep.thickness = 2
	t.set_stylebox("separator", "HSeparator", sep)
	return t


static func _button(t: Theme, type: String, bg: Color, fg: Color, radius: int) -> void:
	t.set_stylebox("normal", type, box(bg, radius, 0.22, 28, 16))
	t.set_stylebox("hover", type, box(bg.lightened(0.08), radius, 0.22, 28, 16))
	t.set_stylebox("pressed", type, box(bg.darkened(0.12), radius, 0.12, 28, 16))
	t.set_stylebox("hover_pressed", type, box(bg.darkened(0.12), radius, 0.12, 28, 16))
	t.set_stylebox("disabled", type, box(DISABLED, radius, 0.12, 28, 16))
	t.set_stylebox("focus", type, StyleBoxEmpty.new())
	for state in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_hover_pressed_color"]:
		t.set_color(state, type, fg)
	t.set_color("font_disabled_color", type, Color(INK, 0.45))
	t.set_font("font", type, FONT_BOLD)

extends RefCounted
class_name UITheme
## Design system: palette, Sahel typography, styleboxes, Persian number helper.

const BG := Color("#070b12")
const PANEL := Color("#0f1725")
const PANEL_2 := Color("#16202f")
const YELLOW := Color("#ffd24a")
const CYAN := Color("#46d9d2")
const RED := Color("#ff5a5f")
const BLUE := Color("#4c8dff")
const TEXT := Color("#e8eef8")
const MUTED := Color("#8fa0b8")
const LINE := Color("#26344a")
const GOLD := Color("#ffd24a")
const SILVER := Color("#c8d3e2")
const BRONZE := Color("#c8895a")
const PANEL_DEEP := Color("#0a111c")

# --- semantic accents -----------------------------------------------------
const HP := Color("#46d9d2")
const DAMAGE := Color("#ffd24a")
const RATE := Color("#4c8dff")
const RANGE := Color("#7fb6ff")
const REGEN := Color("#46d9a2")
const CURRENCY := Color("#ffd24a")
const CHARGE := Color("#46d9d2")
const SUCCESS := Color("#46d9a2")

# --- spacing scale (4-unit rhythm) ---------------------------------------
const S1 := 4
const S2 := 8
const S3 := 12
const S4 := 16
const S5 := 20
const S6 := 24
const S8 := 32

# --- type scale -----------------------------------------------------------
const FS_XS := 11
const FS_SM := 13
const FS_BASE := 15
const FS_LG := 18
const FS_XL := 24
const FS_DISPLAY := 32

# --- shape ----------------------------------------------------------------
const RADIUS_SM := 8
const RADIUS_MD := 10
const RADIUS_LG := 14
const BORDER := 1
const TOUCH := 44.0

# --- motion ---------------------------------------------------------------
const DUR_FAST := 0.12
const DUR_BASE := 0.22
const DUR_SLOW := 0.38
const EASE_OUT := Tween.EASE_OUT
const EASE_IN_OUT := Tween.EASE_IN_OUT

static var _theme: Theme = null
static var _fonts: Dictionary = {}


static func font(weight := "regular") -> Font:
	if _fonts.has(weight):
		return _fonts[weight]
	var path := "res://assets/fonts/Sahel-Regular.ttf"
	match weight:
		"bold":
			path = "res://assets/fonts/Sahel-Bold.ttf"
		"semi":
			path = "res://assets/fonts/Sahel-SemiBold.ttf"
		"light":
			path = "res://assets/fonts/Sahel-Light.ttf"
	var f: Font = load(path)
	if f == null:
		f = ThemeDB.fallback_font
	_fonts[weight] = f
	return f


static func get_theme() -> Theme:
	if _theme == null:
		_theme = _build()
	return _theme


static func _build() -> Theme:
	var t := Theme.new()
	t.default_font = font("regular")
	t.default_font_size = 16

	t.set_color("font_color", "Label", TEXT)

	t.set_font("font", "Button", font("semi"))
	t.set_font_size("font_size", "Button", 16)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color("#ffffff"))
	t.set_color("font_pressed_color", "Button", YELLOW)
	t.set_color("font_focus_color", "Button", TEXT)
	t.set_color("font_disabled_color", "Button", Color("#55647a"))
	t.set_stylebox("normal", "Button", button_sb("normal"))
	t.set_stylebox("hover", "Button", button_sb("hover"))
	t.set_stylebox("pressed", "Button", button_sb("pressed"))
	t.set_stylebox("disabled", "Button", button_sb("disabled"))
	t.set_stylebox("focus", "Button", focus_sb())

	var p := panel_sb(PANEL, RADIUS_LG, LINE, BORDER)
	t.set_stylebox("panel", "Panel", p)
	t.set_stylebox("panel", "PanelContainer", p)

	t.set_stylebox("background", "ProgressBar", panel_sb(Color("#0a111c"), 6, LINE, 1))
	t.set_stylebox("fill", "ProgressBar", panel_sb(CYAN, 6))
	t.set_color("font_color", "ProgressBar", TEXT)
	t.set_font_size("font_size", "ProgressBar", 12)

	t.set_stylebox("slider", "HSlider", panel_sb(Color("#0a111c"), 4, LINE, 1))
	t.set_stylebox("grabber_area", "HSlider", panel_sb(YELLOW, 4))
	t.set_stylebox("grabber_area_highlight", "HSlider", panel_sb(YELLOW, 4))

	t.set_font("normal_font", "RichTextLabel", font("regular"))
	t.set_font_size("normal_font_size", "RichTextLabel", 15)
	t.set_color("default_color", "RichTextLabel", TEXT)

	var le := panel_sb(Color("#0a111c"), 10, Color("#34496a"), 1)
	le.content_margin_left = 14.0
	le.content_margin_right = 14.0
	le.content_margin_top = 10.0
	le.content_margin_bottom = 10.0
	t.set_stylebox("normal", "LineEdit", le)
	var le_focus := panel_sb(Color("#0a111c"), 10, YELLOW, 1)
	le_focus.content_margin_left = 14.0
	le_focus.content_margin_right = 14.0
	le_focus.content_margin_top = 10.0
	le_focus.content_margin_bottom = 10.0
	t.set_stylebox("focus", "LineEdit", le_focus)
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", MUTED)
	t.set_color("caret_color", "LineEdit", YELLOW)
	t.set_color("selection_color", "LineEdit", Color(1.0, 0.82, 0.29, 0.25))

	t.set_stylebox("panel", "TooltipPanel", panel_sb(PANEL_2, 10))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_font_size("font_size", "TooltipLabel", 13)
	return t


static func panel_sb(bg := PANEL, radius := RADIUS_LG, border := LINE, bw := BORDER) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.border_color = border
	sb.border_width_left = bw
	sb.border_width_top = bw
	sb.border_width_right = bw
	sb.border_width_bottom = bw
	sb.anti_aliasing = true
	return sb


static func icon_button_sb(state: String, radius := RADIUS_SM) -> StyleBoxFlat:
	var sb := panel_sb(Color("#182333"), radius, LINE, BORDER)
	match state:
		"hover":
			sb.bg_color = Color("#1e2c40")
			sb.border_color = Color("#3a5474")
		"pressed":
			sb.bg_color = Color("#111a27")
			sb.border_color = YELLOW
		"disabled":
			sb.bg_color = Color("#0d141f")
			sb.border_color = Color("#1b2636")
	sb.content_margin_left = 0.0
	sb.content_margin_right = 0.0
	sb.content_margin_top = 0.0
	sb.content_margin_bottom = 0.0
	return sb


static func button_sb(state: String) -> StyleBoxFlat:
	var sb := panel_sb(Color("#182333"), RADIUS_MD, LINE, BORDER)
	match state:
		"hover":
			sb.bg_color = Color("#1e2c40")
			sb.border_color = Color("#3a5474")
		"pressed":
			sb.bg_color = Color("#111a27")
			sb.border_color = YELLOW
		"disabled":
			sb.bg_color = Color("#0d141f")
			sb.border_color = Color("#1b2636")
	sb.content_margin_left = 20.0
	sb.content_margin_right = 20.0
	sb.content_margin_top = 11.0
	sb.content_margin_bottom = 11.0
	return sb


static func primary_sb(state: String) -> StyleBoxFlat:
	var sb := panel_sb(YELLOW, RADIUS_MD, YELLOW, BORDER)
	sb.bg_color = YELLOW
	match state:
		"hover":
			sb.bg_color = Color("#ffe27a")
		"pressed":
			sb.bg_color = Color("#e5b93a")
		"disabled":
			sb.bg_color = Color("#3a3524")
			sb.border_color = Color("#4a4430")
	sb.content_margin_left = 20.0
	sb.content_margin_right = 20.0
	sb.content_margin_top = 11.0
	sb.content_margin_bottom = 11.0
	return sb


static func focus_sb() -> StyleBoxFlat:
	var sb := panel_sb(Color(0, 0, 0, 0), RADIUS_MD, Color(1.0, 0.82, 0.29, 0.7), 2)
	sb.expand_margin_left = 2.0
	sb.expand_margin_right = 2.0
	sb.expand_margin_top = 2.0
	sb.expand_margin_bottom = 2.0
	return sb


static func pill_sb(accent: Color) -> StyleBoxFlat:
	var sb := panel_sb(Color(0.043, 0.071, 0.106, 0.92), RADIUS_SM, Color(accent.r, accent.g, accent.b, 0.30), BORDER)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 7.0
	sb.content_margin_bottom = 7.0
	return sb


static func card_sb(accent: Color, selected: bool) -> StyleBoxFlat:
	var sb := panel_sb(Color("#121b29") if not selected else Color("#1a2536"), RADIUS_LG, Color(accent.r, accent.g, accent.b, 0.85 if selected else 0.28), 2 if selected else BORDER)
	sb.content_margin_left = 18.0
	sb.content_margin_right = 18.0
	sb.content_margin_top = 18.0
	sb.content_margin_bottom = 18.0
	return sb


# --- Persian text helpers --------------------------------------------------
static func fa(v: Variant) -> String:
	var s := str(v)
	var out := ""
	for i in s.length():
		var idx := "0123456789".find(s[i])
		out += "۰۱۲۳۴۵۶۷۸۹"[idx] if idx >= 0 else s[i]
	return out


static func num(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "٬" + out
	return ("-" if v < 0 else "") + fa(out)


## Decimal value with Persian digits and the Persian decimal separator.
static func dec(v: float, digits := 1) -> String:
	var s := String.num(absf(v), digits)
	if s.contains("."):
		s = s.rstrip("0").rstrip(".")
	return ("−" if v < 0.0 else "") + fa(s.replace(".", "٫"))


## Trimmed whole number, e.g. 120.0 -> "۱۲۰".
static func whole(v: float) -> String:
	return fa(roundi(v))


static func pct(v: float) -> String:
	return fa(roundi(v * 100.0)) + "٪"


# --- responsive helpers ----------------------------------------------------
static func is_portrait(vp: Vector2) -> bool:
	return vp.y > vp.x * 1.02


static func is_compact(vp: Vector2) -> bool:
	return vp.x < 900.0 or is_portrait(vp)


static func rtl(c: Control) -> void:
	c.layout_direction = Control.LAYOUT_DIRECTION_RTL

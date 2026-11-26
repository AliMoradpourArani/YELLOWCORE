extends Control
class_name WaveMeter
## Ten-segment stage progress meter. Completed waves fill, the active wave
## pulses and the boss segment is visually distinct (wider + red crown).

const TOTAL := 10
const GAP := 4.0
const BOSS_WIDTH := 1.4

var stage := 1
var current := 1
var completed := 0
var active := false

var _flash := 0.0
var _flash_idx := -1
var _time := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The meter stretches to whatever span the HUD gives it; a fixed minimum was
	# what pushed the bar under the top-rail buttons on narrow screens.
	custom_minimum_size = Vector2(0, 22)
	resized.connect(queue_redraw)


func set_state(stage_no: int, wave_no: int, is_active: bool, completed_count: int) -> void:
	var prev := completed
	stage = stage_no
	current = clampi(wave_no, 1, TOTAL)
	active = is_active
	completed = clampi(completed_count, 0, TOTAL)
	if completed > prev:
		_flash_idx = completed - 1
		_flash = 1.0
	queue_redraw()


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 2.2)
		queue_redraw()
	if active:
		_time += delta
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := minf(size.y - 4.0, 14.0)
	if w <= 8.0 or h <= 2.0:
		return
	var y := (size.y - h) * 0.5 + 2.0
	var units := 9.0 + BOSS_WIDTH
	var unit_w := (w - GAP * 9.0) / units
	var x := 0.0
	var pulse := 0.5 + 0.5 * sin(_time * 4.0)
	for i in TOTAL:
		var bw := unit_w * (BOSS_WIDTH if i == 9 else 1.0)
		var r := Rect2(x, y, bw, h)
		var boss := i == 9
		var base := Color("#0a111c")
		draw_rect(r, base)
		var done := i < completed
		var is_current := i == completed and i < TOTAL
		if done:
			draw_rect(r, Color(UITheme.RED if boss else UITheme.YELLOW, 0.92))
		elif is_current:
			draw_rect(r, Color(UITheme.RED if boss else UITheme.YELLOW, 0.18 + 0.16 * pulse))
		var border := Color(UITheme.RED if boss else UITheme.LINE, 0.85 if boss else 0.7)
		draw_rect(r, border, false, 1.0)
		if boss:
			var cx := r.position.x + bw * 0.5
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx, r.position.y - 5.0),
				Vector2(cx - 4.0, r.position.y - 1.5),
				Vector2(cx + 4.0, r.position.y - 1.5),
			]), Color(UITheme.RED, 0.55 + 0.35 * pulse))
		if i == _flash_idx and _flash > 0.0:
			var grow := (1.0 - _flash) * 4.0
			draw_rect(r.grow(grow), Color(1.0, 1.0, 1.0, 0.35 * _flash), false, 2.0)
		x += bw + GAP

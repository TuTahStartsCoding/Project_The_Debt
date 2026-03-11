extends CanvasLayer
## MG_rhythm.gd — Rhythm Tap  (งานแรงงาน / แบกของ / ดนตรี)
## กด SPACE / TAP ตอนวงซ้อนกัน  ยิ่งแม่น ยิ่งได้โบนัส

signal completed(result: Dictionary)

## ── Constants ─────────────────────────────────────────────────────────────────
const PERFECT_PX  : float = 10.0
const GOOD_PX     : float = 25.0
const OK_PX       : float = 45.0
const TOTAL_BEATS : int   = 10
const RING_R      : float = 100.0
const START_DIST  : float = 220.0

const C_BG      : Color = Color(0.035, 0.04, 0.09, 1.0)
const C_CYAN    : Color = Color(0.15, 0.85, 1.0,  1.0)
const C_PINK    : Color = Color(1.0,  0.18, 0.55, 1.0)
const C_YELLOW  : Color = Color(1.0,  0.92, 0.12, 1.0)
const C_GREEN   : Color = Color(0.12, 1.0,  0.45, 1.0)
const C_DIM     : Color = Color(0.5,  0.5,  0.55, 1.0)

## ── State ──────────────────────────────────────────────────────────────────────
var _job      : Dictionary = {}
var _beat     : int   = 0
var _score    : int   = 0
var _speed    : float = 90.0
var _dist     : float = START_DIST
var _hit      : bool  = false
var _done     : bool  = false
var _fb_text  : String = ""
var _fb_col   : Color  = C_CYAN
var _fb_timer : float  = 0.0
var _pulse_scale : float = 1.0

## ── UI refs ───────────────────────────────────────────────────────────────────
var _canvas    : Control
var _lbl_name  : Label
var _lbl_beats : Label
var _lbl_fb    : Label
var _lbl_hint  : Label
var _btn_tap   : Button
var _score_dots: Array = []

func _ready() -> void:
	layer = 10
	_build_ui()

func setup(job: Dictionary) -> void:
	_job = job
	_lbl_name.text  = job.get("name", "งาน")
	_lbl_hint.text  = job.get("minigame_hint", "🎵 กด SPACE / TAP ตอนวงซ้อนกัน")
	_speed          = 80.0 + job.get("energy_cost", 15) * 1.5
	_update_beats_label()

## ── Build UI ──────────────────────────────────────────────────────────────────
func _build_ui() -> void:
	## BG gradient effect (2 rects)
	var bg := ColorRect.new()
	bg.color = C_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var bg2 := ColorRect.new()
	bg2.color = Color(0.0, 0.05, 0.12, 0.4)
	bg2.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bg2.offset_top = -200
	add_child(bg2)

	## Draw canvas
	_canvas = Control.new()
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_on_draw)
	add_child(_canvas)

	## ── Header bar ──────────────────────────────────────────────────────────
	var header := ColorRect.new()
	header.color = Color(0.0, 0.0, 0.0, 0.45)
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	header.offset_bottom = 60
	add_child(header)

	## Minigame type chip
	var chip := _make_chip("🎵 RHYTHM", C_PINK)
	chip.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	chip.offset_left = 18; chip.offset_top = 12
	chip.offset_right = 160; chip.offset_bottom = 46
	add_child(chip)

	## Job name
	_lbl_name = Label.new()
	_lbl_name.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_lbl_name.offset_top = 14; _lbl_name.offset_bottom = 50
	_lbl_name.add_theme_font_size_override("font_size", 22)
	_lbl_name.add_theme_color_override("font_color", C_CYAN)
	_lbl_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_lbl_name)

	## Beat counter
	_lbl_beats = Label.new()
	_lbl_beats.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_lbl_beats.offset_right = -16; _lbl_beats.offset_top = 14
	_lbl_beats.offset_left = -160; _lbl_beats.offset_bottom = 46
	_lbl_beats.add_theme_font_size_override("font_size", 16)
	_lbl_beats.add_theme_color_override("font_color", C_DIM)
	_lbl_beats.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_lbl_beats)

	## Score dots row
	var dots_row := HBoxContainer.new()
	dots_row.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	dots_row.offset_top = 62; dots_row.offset_bottom = 82
	dots_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dots_row.add_theme_constant_override("separation", 6)
	add_child(dots_row)
	for i in range(TOTAL_BEATS):
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(16, 16)
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.2, 0.2, 0.2, 0.6)
		s.corner_radius_top_left = 8; s.corner_radius_top_right = 8
		s.corner_radius_bottom_left = 8; s.corner_radius_bottom_right = 8
		dot.add_theme_stylebox_override("panel", s)
		dots_row.add_child(dot)
		_score_dots.append(dot)

	## Feedback
	_lbl_fb = Label.new()
	_lbl_fb.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_lbl_fb.offset_left = -200; _lbl_fb.offset_right = 200
	_lbl_fb.offset_top  = 120;  _lbl_fb.offset_bottom = 180
	_lbl_fb.add_theme_font_size_override("font_size", 42)
	_lbl_fb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_fb.modulate.a = 0.0
	add_child(_lbl_fb)

	## Hint bar at bottom
	var hint_bg := ColorRect.new()
	hint_bg.color = Color(0.0, 0.0, 0.0, 0.4)
	hint_bg.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint_bg.offset_top = -110; hint_bg.offset_bottom = -54
	add_child(hint_bg)
	_lbl_hint = Label.new()
	_lbl_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_lbl_hint.offset_top = -108; _lbl_hint.offset_bottom = -56
	_lbl_hint.add_theme_font_size_override("font_size", 14)
	_lbl_hint.add_theme_color_override("font_color", C_DIM)
	_lbl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_lbl_hint)

	## TAP button
	_btn_tap = _make_btn("▶  TAP  ◀", C_PINK, 24)
	_btn_tap.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_btn_tap.offset_bottom = -12; _btn_tap.offset_top = -56
	_btn_tap.offset_left   = 220; _btn_tap.offset_right = -220
	_btn_tap.pressed.connect(_on_tap)
	add_child(_btn_tap)

## ── Process ───────────────────────────────────────────────────────────────────
func _process(delta: float) -> void:
	if _done: return
	_dist -= _speed * delta
	_pulse_scale = lerpf(_pulse_scale, 1.0, delta * 8.0)
	if _dist < RING_R - OK_PX - 5:
		if not _hit:
			_register(0, "MISS", C_DIM)
		_next_beat()
	if _fb_timer > 0:
		_fb_timer -= delta
		_lbl_fb.modulate.a = clampf(_fb_timer * 3.5, 0.0, 1.0)
	_canvas.queue_redraw()

func _input(event: InputEvent) -> void:
	if _done: return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("interact"):
		_on_tap()

func _on_tap() -> void:
	if _done or _hit: return
	var d : float = abs(_dist - RING_R)
	_pulse_scale = 1.3
	if d <= PERFECT_PX:  _register(3, "✦ PERFECT", C_YELLOW)
	elif d <= GOOD_PX:   _register(2, "GOOD", C_CYAN)
	elif d <= OK_PX:     _register(1, "OK", C_GREEN)
	else:                _register(0, "MISS", C_DIM)
	_hit = true
	_next_beat()

func _register(pts: int, text: String, col: Color) -> void:
	_score += pts
	_fb_text = text
	_lbl_fb.text = text
	_lbl_fb.add_theme_color_override("font_color", col)
	_lbl_fb.modulate.a = 1.0
	_fb_col   = col
	_fb_timer = 0.75
	## Update dot color
	if _beat < _score_dots.size():
		var dot = _score_dots[_beat]
		var dot_col := C_YELLOW if pts == 3 else (C_CYAN if pts == 2 else (C_GREEN if pts == 1 else Color(0.4, 0.2, 0.2, 0.8)))
		var s := StyleBoxFlat.new()
		s.bg_color = dot_col
		s.corner_radius_top_left = 8; s.corner_radius_top_right = 8
		s.corner_radius_bottom_left = 8; s.corner_radius_bottom_right = 8
		dot.add_theme_stylebox_override("panel", s)

func _next_beat() -> void:
	_beat += 1
	_update_beats_label()
	if _beat >= TOTAL_BEATS:
		_finish()
		return
	_dist  = START_DIST
	_hit   = false
	_speed = (80.0 + _job.get("energy_cost", 15) * 1.5) + _beat * 5.0

func _update_beats_label() -> void:
	_lbl_beats.text = "Beat %d / %d" % [_beat, TOTAL_BEATS]

## ── Draw ──────────────────────────────────────────────────────────────────────
func _on_draw() -> void:
	var size := _canvas.size
	var cx   := size.x * 0.5
	var cy   := size.y * 0.5 + 10.0

	## Outer glow ring
	_canvas.draw_arc(Vector2(cx, cy), RING_R + 14, 0, TAU, 128, Color(C_CYAN, 0.06), 20.0)
	_canvas.draw_arc(Vector2(cx, cy), RING_R + 7,  0, TAU, 128, Color(C_CYAN, 0.12), 8.0)

	## Static target ring
	_canvas.draw_arc(Vector2(cx, cy), RING_R, 0, TAU, 128, Color(C_CYAN, 0.35), 2.5)

	## Perfect zone arc (top)
	var pa := asin(clampf(PERFECT_PX / RING_R, -1.0, 1.0))
	_canvas.draw_arc(Vector2(cx, cy), RING_R, -PI/2 - pa, -PI/2 + pa, 32, Color(C_YELLOW, 0.8), 5.0)
	## Good zone arc
	var ga := asin(clampf(GOOD_PX / RING_R, -1.0, 1.0))
	_canvas.draw_arc(Vector2(cx, cy), RING_R, -PI/2 - ga, -PI/2 - pa, 32, Color(C_CYAN, 0.45), 3.5)
	_canvas.draw_arc(Vector2(cx, cy), RING_R, -PI/2 + pa, -PI/2 + ga, 32, Color(C_CYAN, 0.45), 3.5)
	## OK zone arc
	var oa := asin(clampf(OK_PX / RING_R, -1.0, 1.0))
	_canvas.draw_arc(Vector2(cx, cy), RING_R, -PI/2 - oa, -PI/2 - ga, 32, Color(C_GREEN, 0.2), 2.5)
	_canvas.draw_arc(Vector2(cx, cy), RING_R, -PI/2 + ga, -PI/2 + oa, 32, Color(C_GREEN, 0.2), 2.5)

	## Crosshair lines at top of ring
	var top := Vector2(cx, cy - RING_R)
	_canvas.draw_line(top + Vector2(-20, 0), top + Vector2(20, 0), Color(C_YELLOW, 0.6), 1.5)
	_canvas.draw_line(top + Vector2(0, -10), top + Vector2(0, 10), Color(C_YELLOW, 0.6), 1.5)

	## Pulse dot (moving)
	var dot_angle := -PI / 2.0
	var dot_pos   := Vector2(cx, cy) + Vector2(cos(dot_angle), sin(dot_angle)) * _dist
	var ps := _pulse_scale
	_canvas.draw_circle(dot_pos, 22.0 * ps, Color(C_PINK, 0.12))
	_canvas.draw_circle(dot_pos, 14.0 * ps, Color(C_PINK, 0.30))
	_canvas.draw_circle(dot_pos, 8.0  * ps, C_PINK)
	## Tail
	for i in range(1, 5):
		var tail_pos := dot_pos + Vector2(0, i * (8.0 + _speed * 0.01))
		_canvas.draw_circle(tail_pos, (5.0 - i) * ps, Color(C_PINK, 0.25 - i * 0.05))

## ── Finish ────────────────────────────────────────────────────────────────────
func _finish() -> void:
	if _done: return
	_done = true
	_btn_tap.visible = false
	_lbl_hint.visible = false

	var pct         : float = float(_score) / (TOTAL_BEATS * 3.0)
	var success     : bool  = pct >= 0.40
	var bonus_money : float = pct * float(_job.get("reward", 200)) * 0.50
	var energy_bonus: float = 0.0
	if pct >= 0.80: energy_bonus = 10.0
	elif pct >= 0.55: energy_bonus = 5.0

	## Grade
	var grade := "S" if pct >= 0.90 else ("A" if pct >= 0.70 else ("B" if pct >= 0.55 else ("C" if pct >= 0.40 else "D")))
	var grade_col := C_YELLOW if grade == "S" else (C_CYAN if grade in ["A","B"] else C_DIM)

	## Result overlay
	var overlay := ColorRect.new()
	overlay.color = Color(0.0, 0.0, 0.0, 0.7)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -280; panel.offset_right  = 280
	panel.offset_top  = -180; panel.offset_bottom = 180
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.05, 0.07, 0.14, 0.97)
	ps.border_color = grade_col
	for side in ["left","right","top","bottom"]: ps.set("border_width_%s" % side, 2)
	ps.corner_radius_top_left = 16; ps.corner_radius_top_right = 16
	ps.corner_radius_bottom_left = 16; ps.corner_radius_bottom_right = 16
	ps.content_margin_left = 28; ps.content_margin_right = 28
	ps.content_margin_top = 22; ps.content_margin_bottom = 22
	panel.add_theme_stylebox_override("panel", ps)
	add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	## Grade big
	var lbl_grade := Label.new()
	lbl_grade.text = "GRADE  %s" % grade
	lbl_grade.add_theme_font_size_override("font_size", 52)
	lbl_grade.add_theme_color_override("font_color", grade_col)
	lbl_grade.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(lbl_grade)

	## Score bar
	var lbl_score := Label.new()
	lbl_score.text = "Score: %d / %d  (%d%%)" % [_score, TOTAL_BEATS * 3, int(pct * 100)]
	lbl_score.add_theme_font_size_override("font_size", 17)
	lbl_score.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8, 1.0))
	lbl_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(lbl_score)

	## Separator
	var sep := HSeparator.new()
	var sep_s := StyleBoxFlat.new(); sep_s.bg_color = Color(grade_col, 0.3)
	sep.add_theme_stylebox_override("separator", sep_s)
	vbox.add_child(sep)

	## Bonus
	if bonus_money > 0:
		var lbl_bonus := Label.new()
		lbl_bonus.text = "💰 โบนัส  +$%.0f" % bonus_money
		lbl_bonus.add_theme_font_size_override("font_size", 20)
		lbl_bonus.add_theme_color_override("font_color", C_YELLOW)
		lbl_bonus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(lbl_bonus)
	if energy_bonus > 0:
		var lbl_en := Label.new()
		lbl_en.text = "⚡ พลังงาน  +%.0f%%" % energy_bonus
		lbl_en.add_theme_font_size_override("font_size", 18)
		lbl_en.add_theme_color_override("font_color", C_GREEN)
		lbl_en.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(lbl_en)

	## Flavor
	var flavor := "มือไม่หยุด ทำงานได้ลื่น!" if success else "จังหวะเสียไปบ้าง แต่ยังพอไหว"
	var lbl_fl := Label.new()
	lbl_fl.text = flavor
	lbl_fl.add_theme_font_size_override("font_size", 14)
	lbl_fl.add_theme_color_override("font_color", C_DIM)
	lbl_fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(lbl_fl)

	## Continue button
	var btn := _make_btn("รับเงิน  →", C_CYAN, 20)
	btn.custom_minimum_size = Vector2(0, 48)
	btn.pressed.connect(func() -> void:
		completed.emit({"success": success, "bonus_money": bonus_money,
			"energy_bonus": energy_bonus, "flavor": flavor, "grade": grade})
	)
	vbox.add_child(btn)

## ── Helpers ───────────────────────────────────────────────────────────────────
func _make_chip(text: String, col: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", col)
	var s := StyleBoxFlat.new()
	s.bg_color = Color(col.r, col.g, col.b, 0.18)
	s.border_color = Color(col, 0.7)
	for side in ["left","right","top","bottom"]: s.set("border_width_%s" % side, 1)
	s.corner_radius_top_left = 6; s.corner_radius_top_right = 6
	s.corner_radius_bottom_left = 6; s.corner_radius_bottom_right = 6
	s.content_margin_left = 8; s.content_margin_right = 8
	s.content_margin_top = 3; s.content_margin_bottom = 3
	lbl.add_theme_stylebox_override("normal", s)
	return lbl

func _make_btn(text: String, col: Color, fsize: int) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.add_theme_font_size_override("font_size", fsize)
	var n := StyleBoxFlat.new()
	n.bg_color = Color(col.r * 0.12, col.g * 0.12, col.b * 0.12, 1.0)
	n.border_color = col
	for side in ["left","right","top","bottom"]: n.set("border_width_%s" % side, 2)
	n.corner_radius_top_left = 10; n.corner_radius_top_right = 10
	n.corner_radius_bottom_left = 10; n.corner_radius_bottom_right = 10
	var h := n.duplicate(); h.bg_color = Color(col.r * 0.22, col.g * 0.22, col.b * 0.22, 1.0)
	var p := n.duplicate(); p.bg_color = Color(col.r * 0.08, col.g * 0.08, col.b * 0.08, 1.0)
	btn.add_theme_stylebox_override("normal",  n)
	btn.add_theme_stylebox_override("hover",   h)
	btn.add_theme_stylebox_override("pressed", p)
	btn.add_theme_color_override("font_color", col)
	return btn

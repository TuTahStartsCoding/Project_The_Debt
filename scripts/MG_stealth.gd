extends CanvasLayer
## MG_stealth.gd — Stealth Timing  (งานลับ / สอดแนม / ขนยา)
## กดปุ่มขณะแถบอยู่ใน SAFE ZONE สีเขียว

signal completed(result: Dictionary)

const C_BG   : Color = Color(0.02, 0.03, 0.07, 1.0)
const C_CYAN : Color = Color(0.15, 0.85, 1.0,  1.0)
const C_GRN  : Color = Color(0.12, 1.0,  0.45, 1.0)
const C_RED  : Color = Color(1.0,  0.18, 0.18, 1.0)
const C_YEL  : Color = Color(1.0,  0.92, 0.12, 1.0)
const C_DIM  : Color = Color(0.5,  0.5,  0.55, 1.0)
const C_PURP : Color = Color(0.65, 0.15, 1.0,  1.0)

const ROUNDS     : int   = 8
const BAR_W      : float = 560.0
const BAR_H      : float = 40.0
const SAFE_W     : float = 90.0
const SPEED_BASE : float = 180.0

var _job      : Dictionary = {}
var _round    : int   = 0
var _success  : int   = 0
var _pos      : float = 0.0
var _dir      : int   = 1
var _speed    : float = SPEED_BASE
var _safe_st  : float = 150.0
var _done     : bool  = false
var _wait     : bool  = false
var _fb_text  : String = ""
var _fb_col   : Color  = C_GRN
var _fb_timer : float  = 0.0
var _pulse    : float  = 0.0

## UI refs
var _canvas   : Control
var _lbl_name : Label
var _lbl_round: Label
var _lbl_fb   : Label
var _lbl_hint : Label
var _btn_act  : Button

func _ready() -> void:
	layer = 10
	_build_ui()

func setup(job: Dictionary) -> void:
	_job = job
	_lbl_name.text = job.get("name", "งานลับ")
	_lbl_hint.text = job.get("minigame_hint", "👁 กดเมื่อแถบอยู่ใน SAFE ZONE")
	_new_round()

func _new_round() -> void:
	_pos   = 0.0; _dir = 1; _wait = false
	_speed = SPEED_BASE + _round * 24.0
	_safe_st = 60.0 + (_round % 4) * 130.0
	_safe_st = clampf(_safe_st, 30.0, BAR_W - SAFE_W - 30.0)
	_lbl_round.text = "รอบ %d / %d" % [_round + 1, ROUNDS]

func _build_ui() -> void:
	var bg := ColorRect.new(); bg.color = C_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(bg)

	_canvas = Control.new()
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_on_draw); add_child(_canvas)

	## Header
	var hdr := ColorRect.new(); hdr.color = Color(0.0,0.0,0.0,0.45)
	hdr.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hdr.offset_bottom = 58; add_child(hdr)

	var chip := _make_chip("👁 STEALTH", C_PURP)
	chip.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	chip.offset_left = 16; chip.offset_top = 12
	chip.offset_right = 170; chip.offset_bottom = 44; add_child(chip)

	_lbl_name = Label.new()
	_lbl_name.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_lbl_name.offset_top = 13; _lbl_name.offset_bottom = 46
	_lbl_name.add_theme_font_size_override("font_size", 20)
	_lbl_name.add_theme_color_override("font_color", C_PURP)
	_lbl_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; add_child(_lbl_name)

	_lbl_round = Label.new()
	_lbl_round.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_lbl_round.offset_right = -16; _lbl_round.offset_top = 14
	_lbl_round.offset_left = -180; _lbl_round.offset_bottom = 46
	_lbl_round.add_theme_font_size_override("font_size", 16)
	_lbl_round.add_theme_color_override("font_color", C_DIM)
	_lbl_round.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; add_child(_lbl_round)

	## Round dots
	var dots := HBoxContainer.new()
	dots.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	dots.offset_top = 62; dots.offset_bottom = 82
	dots.alignment = BoxContainer.ALIGNMENT_CENTER
	dots.add_theme_constant_override("separation", 8); add_child(dots)
	for i in range(ROUNDS):
		var d := Label.new(); d.text = "◦"
		d.add_theme_font_size_override("font_size", 18)
		d.add_theme_color_override("font_color", C_DIM); dots.add_child(d)
		_score_dots.append(d)

	## Feedback
	_lbl_fb = Label.new()
	_lbl_fb.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_lbl_fb.offset_left = -220; _lbl_fb.offset_right = 220
	_lbl_fb.offset_top = 90; _lbl_fb.offset_bottom = 145
	_lbl_fb.add_theme_font_size_override("font_size", 40)
	_lbl_fb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_fb.modulate.a = 0.0; add_child(_lbl_fb)

	## Hint
	var hint_bg := ColorRect.new(); hint_bg.color = Color(0.0,0.0,0.0,0.4)
	hint_bg.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint_bg.offset_top = -100; hint_bg.offset_bottom = -52; add_child(hint_bg)
	_lbl_hint = Label.new()
	_lbl_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_lbl_hint.offset_top = -98; _lbl_hint.offset_bottom = -54
	_lbl_hint.add_theme_font_size_override("font_size", 13)
	_lbl_hint.add_theme_color_override("font_color", C_DIM)
	_lbl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; add_child(_lbl_hint)

	## ACT button
	_btn_act = _make_btn("▶  ACT  ◀", C_GRN, 24)
	_btn_act.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_btn_act.offset_bottom = -12; _btn_act.offset_top = -58
	_btn_act.offset_left = 220; _btn_act.offset_right = -220
	_btn_act.pressed.connect(_on_act); add_child(_btn_act)

var _score_dots: Array = []

func _process(delta: float) -> void:
	if _done or _wait: return
	_pos += _dir * _speed * delta
	_pulse += delta * 4.0
	if _pos >= BAR_W or _pos <= 0:
		_dir *= -1; _pos = clampf(_pos, 0.0, BAR_W)
	if _fb_timer > 0:
		_fb_timer -= delta
		_lbl_fb.modulate.a = clampf(_fb_timer * 3.0, 0.0, 1.0)
	_canvas.queue_redraw()

func _input(event: InputEvent) -> void:
	if _done or _wait: return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("interact"):
		_on_act()

func _on_act() -> void:
	if _done or _wait: return
	_wait = true
	var in_safe := _pos >= _safe_st and _pos <= _safe_st + SAFE_W
	if in_safe:
		_success += 1
		_lbl_fb.text = "✔  CLEAR"
		_lbl_fb.add_theme_color_override("font_color", C_GRN)
		if _round < _score_dots.size():
			_score_dots[_round].text = "●"
			_score_dots[_round].add_theme_color_override("font_color", C_GRN)
	else:
		_lbl_fb.text = "✘  SPOTTED"
		_lbl_fb.add_theme_color_override("font_color", C_RED)
		if _round < _score_dots.size():
			_score_dots[_round].text = "✕"
			_score_dots[_round].add_theme_color_override("font_color", C_RED)
	_lbl_fb.modulate.a = 1.0; _fb_timer = 0.9
	_round += 1
	if _round >= ROUNDS:
		await get_tree().create_timer(0.95).timeout
		_finish()
	else:
		await get_tree().create_timer(0.95).timeout
		_new_round()

func _on_draw() -> void:
	var vp  := _canvas.size
	var bx  := (vp.x - BAR_W) * 0.5
	var by  := vp.y * 0.5 - 10.0

	## Camera grid background
	for i in range(0, int(vp.y), 30):
		_canvas.draw_line(Vector2(0, i), Vector2(vp.x, i), Color(C_PURP, 0.04), 1.0)
	for i in range(0, int(vp.x), 40):
		_canvas.draw_line(Vector2(i, 0), Vector2(i, vp.y), Color(C_PURP, 0.04), 1.0)

	## Bar BG
	_canvas.draw_rect(Rect2(bx, by - BAR_H/2, BAR_W, BAR_H), Color(0.08, 0.08, 0.12, 0.9))
	_canvas.draw_rect(Rect2(bx, by - BAR_H/2, BAR_W, BAR_H), Color(C_PURP, 0.3), false, 2.0)

	## Danger zone (red edges)
	_canvas.draw_rect(Rect2(bx, by - BAR_H/2, 30, BAR_H), Color(C_RED, 0.25))
	_canvas.draw_rect(Rect2(bx + BAR_W - 30, by - BAR_H/2, 30, BAR_H), Color(C_RED, 0.25))

	## Safe zone
	_canvas.draw_rect(Rect2(bx + _safe_st, by - BAR_H/2, SAFE_W, BAR_H), Color(C_GRN, 0.28))
	_canvas.draw_rect(Rect2(bx + _safe_st, by - BAR_H/2, SAFE_W, BAR_H), Color(C_GRN, 0.7), false, 2.5)
	## Safe label
	var sf_cx := bx + _safe_st + SAFE_W * 0.5
	_canvas.draw_string(ThemeDB.fallback_font, Vector2(sf_cx - 24, by + 6), "SAFE",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(C_GRN, 0.9))

	## Indicator (moving dot)
	var ix := bx + _pos
	var pulse_r := 14.0 + sin(_pulse) * 3.0
	_canvas.draw_circle(Vector2(ix, by), pulse_r + 6, Color(C_YEL, 0.15))
	_canvas.draw_circle(Vector2(ix, by), pulse_r,     Color(C_YEL, 0.6))
	_canvas.draw_circle(Vector2(ix, by), 7,           C_YEL)
	## Triangle pointer above
	var tri : PackedVector2Array = [
		Vector2(ix - 8, by - BAR_H/2 - 16),
		Vector2(ix + 8, by - BAR_H/2 - 16),
		Vector2(ix, by - BAR_H/2 - 2)
	]
	_canvas.draw_colored_polygon(tri, C_YEL)

	## Speed indicator
	var spd_pct := (_speed - SPEED_BASE) / (SPEED_BASE * 1.5)
	_canvas.draw_string(ThemeDB.fallback_font,
		Vector2(bx, by + BAR_H/2 + 12), "⚡ speed: %d" % int(_speed),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(C_DIM, 0.8))

func _finish() -> void:
	if _done: return; _done = true
	_btn_act.visible = false; _lbl_hint.visible = false
	var pct     : float  = float(_success) / float(ROUNDS)
	var success : bool   = _success >= 4
	var bonus   : float  = pct * float(_job.get("reward", 600)) * 0.45
	var en_bon  : float  = 8.0 if pct >= 0.75 else 0.0
	var grade   : String = "S" if pct >= 0.875 else ("A" if pct >= 0.75 else ("B" if pct >= 0.5 else ("C" if pct >= 0.375 else "D")))
	var gcol    : Color  = C_YEL if grade == "S" else (C_PURP if grade in ["A","B"] else C_DIM)
	var flavor  : String = "เคลื่อนไหวในเงา ไม่มีร่องรอย" if success else "กล้องจับได้บ้าง แต่หนีได้ทัน"
	_show_result(grade, gcol, _success, bonus, en_bon, flavor, success)

func _show_result(grade, gcol, suc_count, bonus, en_bon, flavor, success) -> void:
	var ov := ColorRect.new(); ov.color = Color(0,0,0,0.72)
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(ov)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -260; panel.offset_right = 260
	panel.offset_top = -185; panel.offset_bottom = 185
	var ps := StyleBoxFlat.new(); ps.bg_color = Color(0.04, 0.05, 0.11, 0.97)
	ps.border_color = gcol
	for side in ["left","right","top","bottom"]: ps.set("border_width_%s" % side, 2)
	for k in ["corner_radius_top_left","corner_radius_top_right","corner_radius_bottom_left","corner_radius_bottom_right"]: ps.set(k, 14)
	ps.content_margin_left = 24; ps.content_margin_right = 24
	ps.content_margin_top = 20; ps.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", ps); add_child(panel)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 10); panel.add_child(vb)
	var lg := Label.new(); lg.text = "GRADE  %s" % grade
	lg.add_theme_font_size_override("font_size", 50); lg.add_theme_color_override("font_color", gcol)
	lg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vb.add_child(lg)
	var ls := Label.new(); ls.text = "ผ่าน %d / %d รอบ" % [suc_count, ROUNDS]
	ls.add_theme_font_size_override("font_size", 16); ls.add_theme_color_override("font_color", Color(0.8,0.8,0.8))
	ls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vb.add_child(ls)
	var sep := HSeparator.new(); var ss := StyleBoxFlat.new(); ss.bg_color = Color(gcol, 0.3)
	sep.add_theme_stylebox_override("separator", ss); vb.add_child(sep)
	if bonus > 0:
		var lb := Label.new(); lb.text = "💰 โบนัส  +$%.0f" % bonus
		lb.add_theme_font_size_override("font_size", 19); lb.add_theme_color_override("font_color", C_YEL)
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vb.add_child(lb)
	if en_bon > 0:
		var le := Label.new(); le.text = "⚡ พลังงาน  +%.0f%%" % en_bon
		le.add_theme_font_size_override("font_size", 17); le.add_theme_color_override("font_color", C_GRN)
		le.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vb.add_child(le)
	var lf := Label.new(); lf.text = flavor
	lf.add_theme_font_size_override("font_size", 13); lf.add_theme_color_override("font_color", C_DIM)
	lf.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vb.add_child(lf)
	var btn := _make_btn("รับเงิน  →", C_CYAN, 20); btn.custom_minimum_size = Vector2(0, 46)
	btn.pressed.connect(func() -> void:
		completed.emit({"success": success, "bonus_money": bonus, "energy_bonus": en_bon, "flavor": flavor, "grade": grade})
	); vb.add_child(btn)

func _make_chip(text, col) -> Label:
	var lbl := Label.new(); lbl.text = text
	lbl.add_theme_font_size_override("font_size", 13); lbl.add_theme_color_override("font_color", col)
	var s := StyleBoxFlat.new(); s.bg_color = Color(col.r, col.g, col.b, 0.18); s.border_color = Color(col, 0.7)
	for side in ["left","right","top","bottom"]: s.set("border_width_%s" % side, 1)
	for k in ["corner_radius_top_left","corner_radius_top_right","corner_radius_bottom_left","corner_radius_bottom_right"]: s.set(k, 6)
	s.content_margin_left = 8; s.content_margin_right = 8; s.content_margin_top = 3; s.content_margin_bottom = 3
	lbl.add_theme_stylebox_override("normal", s); return lbl

func _make_btn(text, col, fsize) -> Button:
	var btn := Button.new(); btn.text = text
	btn.add_theme_font_size_override("font_size", fsize)
	var n := StyleBoxFlat.new(); n.bg_color = Color(col.r*0.12, col.g*0.12, col.b*0.12, 1.0); n.border_color = col
	for side in ["left","right","top","bottom"]: n.set("border_width_%s" % side, 2)
	for k in ["corner_radius_top_left","corner_radius_top_right","corner_radius_bottom_left","corner_radius_bottom_right"]: n.set(k, 10)
	var h := n.duplicate(); h.bg_color = Color(col.r*0.22, col.g*0.22, col.b*0.22, 1.0)
	btn.add_theme_stylebox_override("normal", n); btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_color_override("font_color", col); return btn

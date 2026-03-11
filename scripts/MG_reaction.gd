extends CanvasLayer
## MG_reaction.gd — Reaction Speed  (งานยาม / ต่อสู้ / ทำงานให้เจ้าหนี้)
## กดปุ่มทันทีที่ signal ปรากฏ ยิ่งเร็ว ยิ่งดี

signal completed(result: Dictionary)

const C_BG   : Color = Color(0.03, 0.03, 0.08, 1.0)
const C_CYAN : Color = Color(0.15, 0.85, 1.0,  1.0)
const C_RED  : Color = Color(1.0,  0.12, 0.12, 1.0)
const C_GRN  : Color = Color(0.12, 1.0,  0.45, 1.0)
const C_YEL  : Color = Color(1.0,  0.92, 0.12, 1.0)
const C_DIM  : Color = Color(0.5,  0.5,  0.55, 1.0)
const C_ORG  : Color = Color(1.0,  0.55, 0.1,  1.0)

const ROUNDS    : int   = 10
const SIG_TIME  : float = 0.8
const WAIT_MIN  : float = 1.0
const WAIT_MAX  : float = 3.0
const PERF_T    : float = 0.2
const GOOD_T    : float = 0.45

var _job       : Dictionary = {}
var _round     : int   = 0
var _hits      : int   = 0
var _total_rt  : float = 0.0
var _state     : String = "wait"
var _sig_timer : float = 0.0
var _wait_timer: float = 0.0
var _rt_start  : float = 0.0
var _done      : bool  = false
var _fb_timer  : float = 0.0
var _pulse     : float = 0.0
var _ring_scale: float = 0.0

## UI
var _canvas    : Control
var _lbl_name  : Label
var _lbl_round : Label
var _lbl_fb    : Label
var _lbl_rt    : Label
var _lbl_hint  : Label
var _btn_hit   : Button
var _score_dots: Array = []

func _ready() -> void:
	layer = 10
	_build_ui()

func setup(job: Dictionary) -> void:
	_job = job
	_lbl_name.text = job.get("name", "งานยาม")
	_lbl_hint.text = job.get("minigame_hint", "⚡ กดทันทีเมื่อสัญญาณปรากฏ!")
	_next_round()

func _next_round() -> void:
	_state = "wait"
	_wait_timer = randf_range(WAIT_MIN, WAIT_MAX)
	_sig_timer  = 0.0
	_ring_scale = 0.0
	_lbl_round.text = "รอบ %d / %d" % [_round + 1, ROUNDS]
	_lbl_rt.text    = ""

func _build_ui() -> void:
	var bg := ColorRect.new(); bg.color = C_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(bg)

	_canvas = Control.new()
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_on_draw); add_child(_canvas)

	## Header
	var hdr := ColorRect.new(); hdr.color = Color(0,0,0,0.45)
	hdr.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hdr.offset_bottom = 58; add_child(hdr)

	var chip := _make_chip("⚡ REACTION", C_ORG)
	chip.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	chip.offset_left = 16; chip.offset_top = 12
	chip.offset_right = 180; chip.offset_bottom = 44; add_child(chip)

	_lbl_name = Label.new()
	_lbl_name.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_lbl_name.offset_top = 13; _lbl_name.offset_bottom = 46
	_lbl_name.add_theme_font_size_override("font_size", 20)
	_lbl_name.add_theme_color_override("font_color", C_ORG)
	_lbl_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; add_child(_lbl_name)

	_lbl_round = Label.new()
	_lbl_round.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_lbl_round.offset_right = -16; _lbl_round.offset_top = 14
	_lbl_round.offset_left = -180; _lbl_round.offset_bottom = 46
	_lbl_round.add_theme_font_size_override("font_size", 16)
	_lbl_round.add_theme_color_override("font_color", C_DIM)
	_lbl_round.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; add_child(_lbl_round)

	## Score dots
	var dots_row := HBoxContainer.new()
	dots_row.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	dots_row.offset_top = 62; dots_row.offset_bottom = 86
	dots_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dots_row.add_theme_constant_override("separation", 6); add_child(dots_row)
	for i in range(ROUNDS):
		var d := Label.new(); d.text = "◦"
		d.add_theme_font_size_override("font_size", 18)
		d.add_theme_color_override("font_color", C_DIM); dots_row.add_child(d)
		_score_dots.append(d)

	## Feedback big
	_lbl_fb = Label.new()
	_lbl_fb.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_lbl_fb.offset_left = -220; _lbl_fb.offset_right = 220
	_lbl_fb.offset_top  = 90; _lbl_fb.offset_bottom = 155
	_lbl_fb.add_theme_font_size_override("font_size", 42)
	_lbl_fb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_fb.modulate.a = 0.0; add_child(_lbl_fb)

	## Reaction time display
	_lbl_rt = Label.new()
	_lbl_rt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_lbl_rt.offset_left = -150; _lbl_rt.offset_right = 150
	_lbl_rt.offset_top  = 160; _lbl_rt.offset_bottom = 195
	_lbl_rt.add_theme_font_size_override("font_size", 18)
	_lbl_rt.add_theme_color_override("font_color", C_YEL)
	_lbl_rt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; add_child(_lbl_rt)

	## Hint
	var hint_bg := ColorRect.new(); hint_bg.color = Color(0,0,0,0.4)
	hint_bg.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint_bg.offset_top = -100; hint_bg.offset_bottom = -52; add_child(hint_bg)
	_lbl_hint = Label.new()
	_lbl_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_lbl_hint.offset_top = -98; _lbl_hint.offset_bottom = -54
	_lbl_hint.add_theme_font_size_override("font_size", 13)
	_lbl_hint.add_theme_color_override("font_color", C_DIM)
	_lbl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; add_child(_lbl_hint)

	## HIT button
	_btn_hit = _make_btn("⚡  HIT  ⚡", C_ORG, 26)
	_btn_hit.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_btn_hit.offset_bottom = -12; _btn_hit.offset_top = -60
	_btn_hit.offset_left = 220; _btn_hit.offset_right = -220
	_btn_hit.pressed.connect(_on_hit); add_child(_btn_hit)

func _process(delta: float) -> void:
	if _done: return
	_pulse += delta * 3.5
	match _state:
		"wait":
			_wait_timer -= delta
			if _wait_timer <= 0:
				_state = "signal"
				_rt_start = Time.get_ticks_msec() / 1000.0
				_sig_timer = SIG_TIME
				_ring_scale = 0.0
		"signal":
			_ring_scale = minf(_ring_scale + delta * 8.0, 1.0)
			_sig_timer -= delta
			if _sig_timer <= 0:
				## Miss
				_register_miss()
		"wait_next":
			pass
	if _fb_timer > 0:
		_fb_timer -= delta
		_lbl_fb.modulate.a = clampf(_fb_timer * 3.0, 0.0, 1.0)
	_canvas.queue_redraw()

func _input(event: InputEvent) -> void:
	if _done: return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("interact"):
		_on_hit()

func _on_hit() -> void:
	if _done: return
	if _state == "signal":
		var rt := (Time.get_ticks_msec() / 1000.0) - _rt_start
		_total_rt += rt
		_hits += 1
		var col: Color
		var txt: String
		if rt <= PERF_T:     col = C_YEL;  txt = "✦ PERFECT  %.0fms" % (rt * 1000)
		elif rt <= GOOD_T:   col = C_GRN;  txt = "GOOD  %.0fms" % (rt * 1000)
		else:                col = C_CYAN; txt = "OK  %.0fms" % (rt * 1000)
		_lbl_fb.text = txt; _lbl_fb.add_theme_color_override("font_color", col)
		_lbl_fb.modulate.a = 1.0; _fb_timer = 0.9
		_lbl_rt.text = "%.0f ms" % (rt * 1000)
		if _round < _score_dots.size():
			var dot = _score_dots[_round]
			dot.text = "●"; dot.add_theme_color_override("font_color", col)
		_round += 1; _lbl_round.text = "รอบ %d / %d" % [minf(_round + 1, ROUNDS), ROUNDS]
		_state = "wait_next"
		await get_tree().create_timer(0.9).timeout
		if _round >= ROUNDS: _finish()
		else: _next_round()
	elif _state == "wait":
		## กดก่อน signal — false start
		_lbl_fb.text = "รอก่อน!"; _lbl_fb.add_theme_color_override("font_color", C_RED)
		_lbl_fb.modulate.a = 1.0; _fb_timer = 0.7
		_wait_timer += 0.5

func _register_miss() -> void:
	_lbl_fb.text = "✘ TOO SLOW"; _lbl_fb.add_theme_color_override("font_color", C_DIM)
	_lbl_fb.modulate.a = 1.0; _fb_timer = 0.9
	if _round < _score_dots.size():
		_score_dots[_round].text = "✕"; _score_dots[_round].add_theme_color_override("font_color", C_RED)
	_round += 1
	_state = "wait_next"
	get_tree().create_timer(0.9).timeout.connect(func() -> void:
		if _round >= ROUNDS: _finish()
		else: _next_round()
	, CONNECT_ONE_SHOT)

func _on_draw() -> void:
	var vp := _canvas.size
	var cx := vp.x * 0.5
	var cy := vp.y * 0.5 - 10.0

	## Background concentric rings (decoration)
	for i in range(1, 5):
		_canvas.draw_arc(Vector2(cx, cy), 60.0 * i, 0, TAU, 64, Color(C_ORG, 0.04), 1.0)

	if _state == "signal":
		## SIGNAL — glowing red circle
		var r : float = 90.0 * _ring_scale
		_canvas.draw_circle(Vector2(cx, cy), r + 30, Color(C_RED, 0.12 * _ring_scale))
		_canvas.draw_circle(Vector2(cx, cy), r + 15, Color(C_RED, 0.25 * _ring_scale))
		_canvas.draw_circle(Vector2(cx, cy), r,       Color(C_RED, 0.55))
		_canvas.draw_arc(Vector2(cx, cy), r + 5, 0, TAU, 64, C_RED, 3.0)
		## Crosshair
		_canvas.draw_line(Vector2(cx - r - 20, cy), Vector2(cx + r + 20, cy), Color(C_RED, 0.5), 2.0)
		_canvas.draw_line(Vector2(cx, cy - r - 20), Vector2(cx, cy + r + 20), Color(C_RED, 0.5), 2.0)
		## "NOW!" text hint
		_canvas.draw_string(ThemeDB.fallback_font, Vector2(cx - 28, cy + 8),
			"NOW!", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(C_YEL, _ring_scale))
	elif _state == "wait":
		## WAIT state — pulsing dim circle
		var pulse_r := 55.0 + sin(_pulse) * 8.0
		_canvas.draw_arc(Vector2(cx, cy), pulse_r, 0, TAU, 64, Color(C_DIM, 0.15), 2.0)
		_canvas.draw_arc(Vector2(cx, cy), pulse_r - 12, 0, TAU, 64, Color(C_DIM, 0.08), 1.0)
		_canvas.draw_string(ThemeDB.fallback_font, Vector2(cx - 22, cy + 7),
			"ready...", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(C_DIM, 0.5))
	else:
		## Wait_next
		_canvas.draw_arc(Vector2(cx, cy), 70, 0, TAU, 64, Color(C_GRN, 0.15), 2.0)

	## Timer bar (signal window)
	if _state == "signal":
		var bar_w : float = 300.0
		var bar_x := cx - bar_w * 0.5
		var bar_y := cy + 140.0
		var pct   := clampf(_sig_timer / SIG_TIME, 0.0, 1.0)
		_canvas.draw_rect(Rect2(bar_x, bar_y, bar_w, 6), Color(0.15, 0.15, 0.15, 0.8))
		_canvas.draw_rect(Rect2(bar_x, bar_y, bar_w * pct, 6), Color(C_RED, 0.9))

func _finish() -> void:
	if _done: return; _done = true
	_btn_hit.visible = false; _lbl_hint.visible = false
	var pct    : float  = float(_hits) / float(ROUNDS)
	var avg_rt : float  = 0.0
	if _hits > 0: avg_rt = _total_rt / float(_hits)
	var success : bool   = _hits >= 6
	var bonus   : float  = pct * float(_job.get("reward", 400)) * 0.45
	var en_bon  : float  = 0.0
	if avg_rt <= PERF_T and _hits >= 7: en_bon = 10.0
	elif _hits >= 8: en_bon = 5.0
	var grade   : String = "S" if pct >= 0.9 else ("A" if pct >= 0.75 else ("B" if pct >= 0.6 else ("C" if pct >= 0.45 else "D")))
	var gcol    : Color  = C_YEL if grade == "S" else (C_ORG if grade in ["A","B"] else C_DIM)
	var flavor  : String = "สายตาเหมือนเลเซอร์ ไม่มีอะไรหลุดผ่านไปได้" if success else "เหนื่อยหน่อย แต่ยังรับงานต่อได้"
	_show_result(grade, gcol, _hits, avg_rt, bonus, en_bon, flavor, success)

func _show_result(grade, gcol, hits, avg_rt, bonus, en_bon, flavor, success) -> void:
	var ov := ColorRect.new(); ov.color = Color(0,0,0,0.72)
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(ov)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -270; panel.offset_right = 270
	panel.offset_top = -195; panel.offset_bottom = 195
	var ps := StyleBoxFlat.new(); ps.bg_color = Color(0.04, 0.04, 0.10, 0.97)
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
	var ls := Label.new(); ls.text = "กด %d / %d ครั้ง  ·  avg %.0f ms" % [hits, ROUNDS, avg_rt * 1000]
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

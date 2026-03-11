extends CanvasLayer
## MG_delivery.gd — Delivery Dodge  (3 Rounds, increasing difficulty)

signal completed(result: Dictionary)

const C_BG    : Color = Color(0.03, 0.04, 0.09, 1.0)
const C_CYAN  : Color = Color(0.15, 0.85, 1.0,  1.0)
const C_PINK  : Color = Color(1.0,  0.18, 0.55, 1.0)
const C_GREEN : Color = Color(0.12, 1.0,  0.45, 1.0)
const C_YEL   : Color = Color(1.0,  0.92, 0.12, 1.0)
const C_RED   : Color = Color(1.0,  0.18, 0.18, 1.0)
const C_DIM   : Color = Color(0.5,  0.5,  0.55, 1.0)

const LANES      : int   = 5
const LANE_W     : float = 130.0
const OBS_BASE   : float = 170.0
const PKG_BONUS  : float = 40.0
const MAX_ROUNDS : int   = 3

## Round time per level (วินาที)
const ROUND_TIMES : Array[float] = [18.0, 15.0, 12.0]
## Speed multiplier per round
const SPEED_MULTS : Array[float] = [1.0,  1.4,  1.9]
## Spawn interval per round (วินาที)
const SPAWN_INTS  : Array[float] = [1.2,  0.85, 0.55]

var _job          : Dictionary = {}
var _done         : bool  = false
var _round        : int   = 0   ## 0-based
var _time_left    : float = ROUND_TIMES[0]
var _lane         : int   = 2
var _score        : float = 0.0
var _pkgs         : int   = 0   ## total across all rounds
var _hits         : int   = 0
var _round_pkgs   : int   = 0   ## pkgs this round
var _obs_speed    : float = OBS_BASE
var _obs          : Array = []
var _spawn_t      : float = 0.0
var _fb_timer     : float = 0.0
var _lane_anim    : float = 2.0
var _between_rounds: bool = false
var _setup_called : bool  = false

var _canvas        : Control
var _lbl_name      : Label
var _lbl_time      : Label
var _lbl_pkgs      : Label
var _lbl_round     : Label
var _lbl_fb        : Label
var _lbl_hint      : Label
var _btn_left      : Button
var _btn_right     : Button
var _round_overlay : Control   ## shown between rounds

func _ready() -> void:
	layer = 10
	_build_ui()
	if not _setup_called:
		await get_tree().process_frame
		await get_tree().process_frame
		setup({"name": "TEST Delivery", "minigame_hint": "🚗 ←→ หลบสิ่งกีดขวาง  เก็บ📦", "reward": 220, "energy_cost": 15})

func setup(job: Dictionary) -> void:
	_setup_called = true
	_job          = job
	_lbl_name.text = job.get("name", "ส่งพัสดุ")
	_lbl_hint.text = job.get("minigame_hint", "🚗 ←→ หลบสิ่งกีดขวาง  เก็บ📦")
	_start_round(0)

func _get_player_y() -> float:
	return get_viewport().get_visible_rect().size.y - 110.0

func _start_round(r: int) -> void:
	_round       = r
	_time_left   = ROUND_TIMES[r]
	_obs_speed   = (OBS_BASE + _job.get("energy_cost", 15) * 2.5) * SPEED_MULTS[r]
	_spawn_t     = 0.0
	_round_pkgs  = 0
	_obs.clear()
	_lane        = 2
	_lane_anim   = 2.0
	_between_rounds = false
	_lbl_round.text = "Round %d / %d" % [r + 1, MAX_ROUNDS]
	if is_instance_valid(_round_overlay):
		_round_overlay.queue_free()
		_round_overlay = null

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = C_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_canvas = Control.new()
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_on_draw)
	add_child(_canvas)

	## Header
	var hdr := ColorRect.new()
	hdr.color = Color(0.0, 0.0, 0.0, 0.45)
	hdr.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hdr.offset_bottom = 58
	add_child(hdr)

	var chip := _make_chip("🚗 DELIVERY", C_CYAN)
	chip.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	chip.offset_left = 16; chip.offset_top = 12
	chip.offset_right = 180; chip.offset_bottom = 44
	add_child(chip)

	_lbl_name = Label.new()
	_lbl_name.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_lbl_name.offset_top = 13; _lbl_name.offset_bottom = 46
	_lbl_name.add_theme_font_size_override("font_size", 20)
	_lbl_name.add_theme_color_override("font_color", C_CYAN)
	_lbl_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_lbl_name)

	## Round label (top right)
	_lbl_round = Label.new()
	_lbl_round.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_lbl_round.offset_right = -16; _lbl_round.offset_top = 13
	_lbl_round.offset_left = -200; _lbl_round.offset_bottom = 44
	_lbl_round.add_theme_font_size_override("font_size", 16)
	_lbl_round.add_theme_color_override("font_color", C_YEL)
	_lbl_round.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_lbl_round)

	_lbl_time = Label.new()
	_lbl_time.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_lbl_time.offset_left = 16; _lbl_time.offset_top = 50
	_lbl_time.offset_right = 180; _lbl_time.offset_bottom = 78
	_lbl_time.add_theme_font_size_override("font_size", 15)
	_lbl_time.add_theme_color_override("font_color", C_DIM)
	add_child(_lbl_time)

	_lbl_pkgs = Label.new()
	_lbl_pkgs.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_lbl_pkgs.offset_right = -16; _lbl_pkgs.offset_top = 50
	_lbl_pkgs.offset_left = -200; _lbl_pkgs.offset_bottom = 78
	_lbl_pkgs.add_theme_font_size_override("font_size", 15)
	_lbl_pkgs.add_theme_color_override("font_color", C_GREEN)
	_lbl_pkgs.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_lbl_pkgs)

	_lbl_fb = Label.new()
	_lbl_fb.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_lbl_fb.offset_left = -200; _lbl_fb.offset_right = 200
	_lbl_fb.offset_top = -160; _lbl_fb.offset_bottom = -90
	_lbl_fb.add_theme_font_size_override("font_size", 36)
	_lbl_fb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_fb.modulate.a = 0.0
	add_child(_lbl_fb)

	## Hint bar
	var hint_bg := ColorRect.new()
	hint_bg.color = Color(0.0, 0.0, 0.0, 0.4)
	hint_bg.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint_bg.offset_top = -100; hint_bg.offset_bottom = -52
	add_child(hint_bg)

	_lbl_hint = Label.new()
	_lbl_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_lbl_hint.offset_top = -98; _lbl_hint.offset_bottom = -54
	_lbl_hint.add_theme_font_size_override("font_size", 13)
	_lbl_hint.add_theme_color_override("font_color", C_DIM)
	_lbl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_lbl_hint)

	_btn_left = _make_btn("◀", C_PINK, 28)
	_btn_left.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_btn_left.offset_left = 60; _btn_left.offset_bottom = -12
	_btn_left.offset_right = 200; _btn_left.offset_top = -58
	_btn_left.pressed.connect(func() -> void: _move(-1))
	add_child(_btn_left)

	_btn_right = _make_btn("▶", C_PINK, 28)
	_btn_right.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_btn_right.offset_right = -60; _btn_right.offset_bottom = -12
	_btn_right.offset_left = -200; _btn_right.offset_top = -58
	_btn_right.pressed.connect(func() -> void: _move(1))
	add_child(_btn_right)

	_update_hud()

func _process(delta: float) -> void:
	if _done or _between_rounds: return
	_time_left -= delta
	_lane_anim = lerpf(_lane_anim, float(_lane), delta * 12.0)

	var player_y   := _get_player_y()
	var vp         := get_viewport().get_visible_rect().size
	var lane_start := (vp.x - LANES * LANE_W) * 0.5
	var px         := lane_start + (_lane_anim + 0.5) * LANE_W

	## Spawn
	_spawn_t += delta
	var cur_spawn_int := SPAWN_INTS[_round]
	if _spawn_t >= cur_spawn_int:
		_spawn_t = 0.0
		_spawn_obs()

	## Move obstacles
	var cur_speed : float = (OBS_BASE + float(_job.get("energy_cost", 15)) * 2.5) * SPEED_MULTS[_round]
	cur_speed += (ROUND_TIMES[_round] - _time_left) * 4.0   ## ramp up within round
	for ob in _obs:
		ob.y += cur_speed * delta

	## Collision
	var new_obs : Array = []
	for ob in _obs:
		if ob.y > vp.y + 40:
			continue
		var ox : float = lane_start + (float(ob.lane) + 0.5) * LANE_W
		if abs(ob.y - player_y) < 32 and abs(ox - px) < 45:
			if ob.is_pkg:
				_pkgs += 1; _round_pkgs += 1; _score += PKG_BONUS
				_show_fb("📦 +$%.0f" % PKG_BONUS, C_GREEN)
			else:
				_hits += 1; _score = maxf(_score - 30, 0)
				_show_fb("💥 HIT!", C_RED)
		else:
			new_obs.append(ob)
	_obs = new_obs

	if _fb_timer > 0:
		_fb_timer -= delta
		_lbl_fb.modulate.a = clampf(_fb_timer * 3.0, 0.0, 1.0)

	_update_hud()
	_canvas.queue_redraw()

	if _time_left <= 0:
		_end_round()

func _end_round() -> void:
	_between_rounds = true
	var next_round := _round + 1
	if next_round >= MAX_ROUNDS:
		## จบเกม
		_finish()
	else:
		## แสดง between-round screen
		_show_round_result(next_round)

func _show_round_result(next_round: int) -> void:
	_round_overlay = Control.new()
	_round_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_round_overlay)

	var ov := ColorRect.new()
	ov.color = Color(0, 0, 0, 0.75)
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_round_overlay.add_child(ov)

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -240; panel.offset_right  = 240
	panel.offset_top  = -160; panel.offset_bottom = 160
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.04, 0.06, 0.13, 0.97)
	ps.border_color = C_YEL
	for side in ["left","right","top","bottom"]: ps.set("border_width_%s" % side, 2)
	for k in ["corner_radius_top_left","corner_radius_top_right","corner_radius_bottom_left","corner_radius_bottom_right"]: ps.set(k, 14)
	ps.content_margin_left = 28; ps.content_margin_right = 28
	ps.content_margin_top = 22; ps.content_margin_bottom = 22
	panel.add_theme_stylebox_override("panel", ps)
	_round_overlay.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	## Round cleared label
	var lt := Label.new()
	lt.text = "✅  Round %d  สำเร็จ!" % _round
	lt.add_theme_font_size_override("font_size", 28)
	lt.add_theme_color_override("font_color", C_GREEN)
	lt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(lt)

	## Stats
	var ls := Label.new()
	ls.text = "📦 %d ชิ้น   💥 %d ครั้ง" % [_round_pkgs, _hits]
	ls.add_theme_font_size_override("font_size", 16)
	ls.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8))
	ls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(ls)

	## Next round warning
	var ln := Label.new()
	var speed_pct := int((SPEED_MULTS[next_round] - 1.0) * 100)
	ln.text = "⚠  Round %d — ความเร็ว +%d%%  เวลา %.0fs" % [next_round + 1, speed_pct, ROUND_TIMES[next_round]]
	ln.add_theme_font_size_override("font_size", 14)
	ln.add_theme_color_override("font_color", C_YEL)
	ln.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(ln)

	var sep := HSeparator.new()
	var ss := StyleBoxFlat.new(); ss.bg_color = Color(C_YEL, 0.3)
	sep.add_theme_stylebox_override("separator", ss)
	vb.add_child(sep)

	var btn := _make_btn("ต่อไป  Round %d  →" % (next_round + 1), C_CYAN, 20)
	btn.custom_minimum_size = Vector2(0, 46)
	btn.pressed.connect(func() -> void: _start_round(next_round))
	vb.add_child(btn)

func _input(event: InputEvent) -> void:
	if _done or _between_rounds: return
	if event.is_action_pressed("move_left"):  _move(-1)
	elif event.is_action_pressed("move_right"): _move(1)

func _move(dir: int) -> void:
	_lane = clampi(_lane + dir, 0, LANES - 1)

func _spawn_obs() -> void:
	var lane   := randi() % LANES
	var is_pkg := randf() < 0.3
	_obs.append({"lane": lane, "y": 60.0, "is_pkg": is_pkg})

func _show_fb(text: String, col: Color) -> void:
	_lbl_fb.text = text
	_lbl_fb.add_theme_color_override("font_color", col)
	_lbl_fb.modulate.a = 1.0; _fb_timer = 0.8

func _update_hud() -> void:
	if _lbl_time == null: return
	_lbl_time.text = "⏱ %.1fs" % maxf(_time_left, 0.0)
	_lbl_pkgs.text = "📦 %d  ·  💥 %d" % [_pkgs, _hits]

func _on_draw() -> void:
	var vp       := _canvas.size
	var ls       := (vp.x - LANES * LANE_W) * 0.5
	var px       := ls + (_lane_anim + 0.5) * LANE_W
	var player_y := vp.y - 110.0

	## Road
	for i in range(LANES):
		var lx := ls + i * LANE_W
		var col := Color(C_CYAN, 0.06) if i % 2 == 0 else Color(0.0, 0.0, 0.0, 0.0)
		_canvas.draw_rect(Rect2(lx, 60, LANE_W, vp.y - 60), col)
		_canvas.draw_line(Vector2(lx, 60), Vector2(lx, vp.y), Color(C_CYAN, 0.12), 1.0)

	## Round progress bar (แถบบนสุด ใต้ header)
	var round_pct := clampf(_time_left / ROUND_TIMES[_round], 0.0, 1.0)
	_canvas.draw_rect(Rect2(0, 58, vp.x, 4), Color(0.1, 0.1, 0.1, 0.8))
	var bar_col := C_GREEN if round_pct > 0.4 else (C_YEL if round_pct > 0.2 else C_RED)
	_canvas.draw_rect(Rect2(0, 58, vp.x * round_pct, 4), bar_col)

	## Overall time bar (ล่าง)
	_canvas.draw_rect(Rect2(0, vp.y - 52, vp.x, 4), Color(0.1, 0.1, 0.1, 0.8))
	var total_time : float = 0.0
	for t in ROUND_TIMES: total_time += t
	var elapsed : float = 0.0
	for r in range(_round): elapsed += ROUND_TIMES[r]
	elapsed += ROUND_TIMES[_round] - _time_left
	var overall_pct := clampf(elapsed / total_time, 0.0, 1.0)
	_canvas.draw_rect(Rect2(0, vp.y - 52, vp.x * overall_pct, 4), Color(C_CYAN, 0.5))

	## Obstacles
	for ob in _obs:
		var ox : float = ls + (float(ob.lane) + 0.5) * LANE_W
		if ob.is_pkg:
			_canvas.draw_rect(Rect2(ox - 18, ob.y - 18, 36, 36), Color(C_GREEN, 0.18))
			_canvas.draw_rect(Rect2(ox - 18, ob.y - 18, 36, 36), Color(C_GREEN, 0.8), false, 2.0)
			_canvas.draw_line(Vector2(ox - 18, ob.y), Vector2(ox + 18, ob.y), Color(C_GREEN, 0.6), 1.5)
			_canvas.draw_line(Vector2(ox, ob.y - 18), Vector2(ox, ob.y + 18), Color(C_GREEN, 0.6), 1.5)
		else:
			_canvas.draw_circle(Vector2(ox, ob.y), 24, Color(C_PINK, 0.18))
			_canvas.draw_circle(Vector2(ox, ob.y), 18, Color(C_PINK, 0.4))
			_canvas.draw_line(Vector2(ox - 14, ob.y - 14), Vector2(ox + 14, ob.y + 14), C_PINK, 3.0)
			_canvas.draw_line(Vector2(ox + 14, ob.y - 14), Vector2(ox - 14, ob.y + 14), C_PINK, 3.0)

	## Player
	_canvas.draw_circle(Vector2(px, player_y), 26, Color(C_CYAN, 0.15))
	_canvas.draw_circle(Vector2(px, player_y), 18, Color(C_CYAN, 0.35))
	_canvas.draw_circle(Vector2(px, player_y), 10, C_CYAN)
	for i in range(1, 4):
		_canvas.draw_line(
			Vector2(px - 10, player_y + i * 12),
			Vector2(px + 10, player_y + i * 12),
			Color(C_CYAN, 0.4 - i * 0.1), 1.0
		)

func _finish() -> void:
	if _done:
		return
	_done = true
	for child in [_btn_left, _btn_right, _lbl_hint]:
		if is_instance_valid(child): child.visible = false
	if is_instance_valid(_round_overlay):
		_round_overlay.queue_free()

	var max_score : float = 0.0
	for t in ROUND_TIMES: max_score += t * PKG_BONUS * 0.3
	var pct       : float  = clampf(_score / maxf(max_score, 1.0), 0.0, 1.0)
	var success   : bool   = _pkgs >= 5 or _hits <= 3
	var bonus     : float  = pct * float(_job.get("reward", 220)) * 0.4
	var en_bonus  : float  = 5.0 if _pkgs >= 10 else 0.0
	var grade     : String = "S" if _pkgs >= 14 else ("A" if _pkgs >= 10 else ("B" if _pkgs >= 6 else ("C" if _pkgs >= 3 else "D")))
	var grade_col : Color  = C_YEL if grade == "S" else (C_CYAN if grade in ["A","B"] else C_DIM)
	var flavor    : String = "ส่งครบทุก round! ลูกค้าพอใจมาก!" if success else "หลบไม่ทัน แต่ยังเอาตัวรอดได้"
	_show_result_panel(grade, grade_col, _pkgs, _hits, bonus, en_bonus, flavor, success)

func _show_result_panel(grade: String, gcol: Color, pkgs: int, hits: int,
		bonus: float, en_bonus: float, flavor: String, success: bool) -> void:
	var overlay := ColorRect.new()
	overlay.color = Color(0.0, 0.0, 0.0, 0.7)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -260; panel.offset_right  = 260
	panel.offset_top  = -185; panel.offset_bottom = 185
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.04, 0.06, 0.13, 0.97)
	ps.border_color = gcol
	for side in ["left","right","top","bottom"]: ps.set("border_width_%s" % side, 2)
	for k in ["corner_radius_top_left","corner_radius_top_right","corner_radius_bottom_left","corner_radius_bottom_right"]: ps.set(k, 14)
	ps.content_margin_left = 24; ps.content_margin_right = 24
	ps.content_margin_top = 20; ps.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", ps)
	add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 9)
	panel.add_child(vb)

	var lg := Label.new(); lg.text = "GRADE  %s" % grade
	lg.add_theme_font_size_override("font_size", 50)
	lg.add_theme_color_override("font_color", gcol)
	lg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vb.add_child(lg)

	var ls2 := Label.new()
	ls2.text = "📦 ส่งได้ %d ชิ้น  (3 rounds)   💥 โดน %d ครั้ง" % [pkgs, hits]
	ls2.add_theme_font_size_override("font_size", 15)
	ls2.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8))
	ls2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vb.add_child(ls2)

	var sep := HSeparator.new()
	var ss := StyleBoxFlat.new(); ss.bg_color = Color(gcol, 0.3)
	sep.add_theme_stylebox_override("separator", ss); vb.add_child(sep)

	if bonus > 0:
		var lb := Label.new(); lb.text = "💰 โบนัส  +$%.0f" % bonus
		lb.add_theme_font_size_override("font_size", 19); lb.add_theme_color_override("font_color", C_YEL)
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vb.add_child(lb)
	if en_bonus > 0:
		var le := Label.new(); le.text = "⚡ พลังงาน  +%.0f%%" % en_bonus
		le.add_theme_font_size_override("font_size", 17); le.add_theme_color_override("font_color", C_GREEN)
		le.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vb.add_child(le)

	var lf := Label.new(); lf.text = flavor
	lf.add_theme_font_size_override("font_size", 13); lf.add_theme_color_override("font_color", C_DIM)
	lf.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vb.add_child(lf)

	var btn := _make_btn("รับเงิน  →", C_CYAN, 20)
	btn.custom_minimum_size = Vector2(0, 46)
	btn.pressed.connect(func() -> void:
		completed.emit({"success": success, "bonus_money": bonus,
			"energy_bonus": en_bonus, "flavor": flavor, "grade": grade})
	); vb.add_child(btn)

func _make_chip(text: String, col: Color) -> Label:
	var lbl := Label.new(); lbl.text = text
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", col)
	var s := StyleBoxFlat.new(); s.bg_color = Color(col.r, col.g, col.b, 0.18)
	s.border_color = Color(col, 0.7)
	for side in ["left","right","top","bottom"]: s.set("border_width_%s" % side, 1)
	for k in ["corner_radius_top_left","corner_radius_top_right","corner_radius_bottom_left","corner_radius_bottom_right"]: s.set(k, 6)
	s.content_margin_left = 8; s.content_margin_right = 8
	s.content_margin_top = 3; s.content_margin_bottom = 3
	lbl.add_theme_stylebox_override("normal", s); return lbl

func _make_btn(text: String, col: Color, fsize: int) -> Button:
	var btn := Button.new(); btn.text = text
	btn.add_theme_font_size_override("font_size", fsize)
	var n := StyleBoxFlat.new()
	n.bg_color = Color(col.r * 0.12, col.g * 0.12, col.b * 0.12, 1.0)
	n.border_color = col
	for side in ["left","right","top","bottom"]: n.set("border_width_%s" % side, 2)
	for k in ["corner_radius_top_left","corner_radius_top_right","corner_radius_bottom_left","corner_radius_bottom_right"]: n.set(k, 10)
	var h := n.duplicate(); h.bg_color = Color(col.r * 0.22, col.g * 0.22, col.b * 0.22, 1.0)
	btn.add_theme_stylebox_override("normal", n); btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_color_override("font_color", col); return btn

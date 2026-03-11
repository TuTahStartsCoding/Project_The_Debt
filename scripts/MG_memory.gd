extends CanvasLayer
## MG_memory.gd — Memory Match

signal completed(result: Dictionary)

const C_BG   : Color = Color(0.03, 0.05, 0.10, 1.0)
const C_CYAN : Color = Color(0.15, 0.85, 1.0,  1.0)
const C_PINK : Color = Color(1.0,  0.18, 0.55, 1.0)
const C_GRN  : Color = Color(0.12, 1.0,  0.45, 1.0)
const C_YEL  : Color = Color(1.0,  0.92, 0.12, 1.0)
const C_DIM  : Color = Color(0.5,  0.5,  0.55, 1.0)
const C_PURP : Color = Color(0.65, 0.15, 1.0,  1.0)

const GRID_COLS  : int   = 4
const GRID_ROWS  : int   = 4
const CARD_W     : int   = 120
const CARD_H     : int   = 100
const CARD_GAP   : int   = 12
const TOTAL_TIME : float = 60.0
const PEEK_TIME  : float = 1.8
const TOTAL_PAIRS: int   = GRID_COLS * GRID_ROWS / 2

var _job       : Dictionary = {}
var _cards     : Array      = []
var _selected  : Array      = []
var _matches   : int   = 0
var _time_left : float = TOTAL_TIME
var _peek_done : bool  = false
var _locked    : bool  = true
var _done      : bool  = false
var _fb_timer  : float = 0.0
var _setup_called: bool = false

const SYMBOLS : Array = ["🌀","⚡","💊","🔑","🎯","👁","💀","🔥"]

var _lbl_name  : Label
var _lbl_time  : Label
var _lbl_match : Label
var _lbl_fb    : Label
var _lbl_hint  : Label
var _grid_cont : Control

func _ready() -> void:
	layer = 10
	_build_ui()
	## ถ้ารัน scene ตรงๆ (ไม่ผ่าน MiniGameManager) ให้ setup ด้วย dummy job
	if not _setup_called:
		await get_tree().process_frame
		await get_tree().process_frame
		setup({"name": "TEST Memory", "minigame_hint": "🧠 คลิกเปิดการ์ดและจับคู่ให้ครบ", "reward": 200})

func setup(job: Dictionary) -> void:
	_setup_called = true
	_job = job
	_lbl_name.text = job.get("name", "จำและจับคู่")
	_lbl_hint.text = job.get("minigame_hint", "🧠 คลิกเปิดการ์ดและจับคู่ให้ครบ")
	## รอให้ viewport พร้อมก่อนสร้างการ์ด
	await get_tree().process_frame
	await get_tree().process_frame
	_make_cards()
	await get_tree().create_timer(0.3).timeout
	_show_all_peek()
	await get_tree().create_timer(PEEK_TIME).timeout
	_hide_peek()
	_peek_done = true
	_locked = false

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = C_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var hdr := ColorRect.new()
	hdr.color = Color(0, 0, 0, 0.45)
	hdr.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hdr.offset_bottom = 58
	add_child(hdr)

	var chip := _make_chip("🧠 MEMORY", C_PURP)
	chip.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	chip.offset_left = 16; chip.offset_top = 12
	chip.offset_right = 170; chip.offset_bottom = 44
	add_child(chip)

	_lbl_name = Label.new()
	_lbl_name.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_lbl_name.offset_top = 13; _lbl_name.offset_bottom = 46
	_lbl_name.add_theme_font_size_override("font_size", 20)
	_lbl_name.add_theme_color_override("font_color", C_PURP)
	_lbl_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_lbl_name)

	_lbl_time = Label.new()
	_lbl_time.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_lbl_time.offset_right = -16; _lbl_time.offset_top = 14
	_lbl_time.offset_left = -180; _lbl_time.offset_bottom = 46
	_lbl_time.add_theme_font_size_override("font_size", 16)
	_lbl_time.add_theme_color_override("font_color", C_DIM)
	_lbl_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_lbl_time)

	_lbl_match = Label.new()
	_lbl_match.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_lbl_match.offset_top = 60; _lbl_match.offset_bottom = 85
	_lbl_match.add_theme_font_size_override("font_size", 15)
	_lbl_match.add_theme_color_override("font_color", C_GRN)
	_lbl_match.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_lbl_match)

	## Grid container เต็มจอ — การ์ดจะ position ตาม viewport จริงใน _make_cards
	_grid_cont = Control.new()
	_grid_cont.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_grid_cont)

	_lbl_fb = Label.new()
	_lbl_fb.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_lbl_fb.offset_top = -110; _lbl_fb.offset_bottom = -60
	_lbl_fb.add_theme_font_size_override("font_size", 26)
	_lbl_fb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_fb.modulate.a = 0.0
	add_child(_lbl_fb)

	var hint_bg := ColorRect.new()
	hint_bg.color = Color(0, 0, 0, 0.4)
	hint_bg.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint_bg.offset_top = -52; hint_bg.offset_bottom = -8
	add_child(hint_bg)

	_lbl_hint = Label.new()
	_lbl_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_lbl_hint.offset_top = -50; _lbl_hint.offset_bottom = -10
	_lbl_hint.add_theme_font_size_override("font_size", 13)
	_lbl_hint.add_theme_color_override("font_color", C_DIM)
	_lbl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_lbl_hint)

func _make_cards() -> void:
	## ล้างการ์ดเก่า (กรณีเรียกซ้ำ)
	for c in _cards:
		if is_instance_valid(c.btn):
			c.btn.queue_free()
	_cards.clear()
	_selected.clear()
	_matches = 0

	## คำนวณตำแหน่งจาก viewport จริง
	var vp_size := get_viewport().get_visible_rect().size
	print("VP SIZE in _make_cards: ", vp_size)

	var total_w : int = GRID_COLS * CARD_W + (GRID_COLS - 1) * CARD_GAP
	var total_h : int = GRID_ROWS * CARD_H + (GRID_ROWS - 1) * CARD_GAP
	var origin_x : float = (vp_size.x - float(total_w)) * 0.5
	var origin_y : float = (vp_size.y - float(total_h)) * 0.5 + 10.0

	print("Grid origin: ", origin_x, ", ", origin_y)
	print("Grid size: ", total_w, "x", total_h)

	var vals := SYMBOLS.duplicate()
	vals.append_array(SYMBOLS.duplicate())
	vals.shuffle()

	for i in range(GRID_COLS * GRID_ROWS):
		var col := i % GRID_COLS
		var row := i / GRID_COLS
		var btn := Button.new()
		btn.position = Vector2(
			origin_x + float(col * (CARD_W + CARD_GAP)),
			origin_y + float(row * (CARD_H + CARD_GAP))
		)
		btn.size = Vector2(float(CARD_W), float(CARD_H))
		btn.text = "?"
		btn.add_theme_font_size_override("font_size", 28)
		_style_card_back(btn)
		var idx := i
		btn.pressed.connect(func() -> void: _on_card_press(idx))
		_grid_cont.add_child(btn)
		_cards.append({"val": vals[i], "flipped": false, "matched": false, "btn": btn})

	_update_hud()

func _style_card_back(btn: Button) -> void:
	var n := StyleBoxFlat.new()
	n.bg_color = Color(0.07, 0.10, 0.18, 1.0)
	n.border_color = Color(C_PURP, 0.5)
	for side in ["left","right","top","bottom"]: n.set("border_width_%s" % side, 2)
	for k in ["corner_radius_top_left","corner_radius_top_right","corner_radius_bottom_left","corner_radius_bottom_right"]: n.set(k, 10)
	var h := n.duplicate(); h.bg_color = Color(0.10, 0.14, 0.24, 1.0)
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover",  h)
	btn.add_theme_color_override("font_color", Color(C_PURP, 0.5))
	btn.text = "?"

func _style_card_front(btn: Button, val: String, matched: bool) -> void:
	var col := C_GRN if matched else C_CYAN
	var n := StyleBoxFlat.new()
	n.bg_color = Color(col.r * 0.15, col.g * 0.15, col.b * 0.15, 1.0)
	n.border_color = col
	for side in ["left","right","top","bottom"]: n.set("border_width_%s" % side, 2)
	for k in ["corner_radius_top_left","corner_radius_top_right","corner_radius_bottom_left","corner_radius_bottom_right"]: n.set(k, 10)
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover",  n)
	btn.add_theme_color_override("font_color", col)
	btn.text = val

func _show_all_peek() -> void:
	for c in _cards:
		_style_card_front(c.btn, c.val, false)

func _hide_peek() -> void:
	for c in _cards:
		if not c.matched:
			_style_card_back(c.btn)
			c.flipped = false

func _on_card_press(idx: int) -> void:
	if _locked or _done: return
	var c = _cards[idx]
	if c.flipped or c.matched: return
	c.flipped = true
	_style_card_front(c.btn, c.val, false)
	_selected.append(idx)
	if _selected.size() == 2:
		_locked = true
		get_tree().create_timer(0.55).timeout.connect(_check_match, CONNECT_ONE_SHOT)

func _check_match() -> void:
	var i0 : int = _selected[0]
	var i1 : int = _selected[1]
	var c0 = _cards[i0]
	var c1 = _cards[i1]
	if c0.val == c1.val:
		c0.matched = true; c1.matched = true
		_style_card_front(c0.btn, c0.val, true)
		_style_card_front(c1.btn, c1.val, true)
		c0.btn.disabled = true; c1.btn.disabled = true
		_matches += 1
		_lbl_fb.text = "✔  MATCH!"
		_lbl_fb.add_theme_color_override("font_color", C_GRN)
		_lbl_fb.modulate.a = 1.0; _fb_timer = 0.8
		if _matches >= TOTAL_PAIRS:
			await get_tree().create_timer(0.5).timeout
			_finish()
			return
	else:
		_lbl_fb.text = "✘  NO MATCH"
		_lbl_fb.add_theme_color_override("font_color", C_DIM)
		_lbl_fb.modulate.a = 1.0; _fb_timer = 0.8
		c0.flipped = false; c1.flipped = false
		_style_card_back(c0.btn); _style_card_back(c1.btn)
	_selected.clear()
	_locked = false
	_update_hud()

func _process(delta: float) -> void:
	if _done: return
	if _peek_done:
		_time_left -= delta
		if _time_left <= 0.0:
			_finish()
	if _fb_timer > 0:
		_fb_timer -= delta
		_lbl_fb.modulate.a = clampf(_fb_timer * 3.0, 0.0, 1.0)
	_update_hud()

func _update_hud() -> void:
	if _lbl_match == null: return
	_lbl_match.text = "จับคู่ได้ %d / %d คู่" % [_matches, TOTAL_PAIRS]
	var t_col := C_GRN if _time_left > 20 else (C_YEL if _time_left > 10 else C_PINK)
	_lbl_time.text = "⏱ %.0fs" % maxf(_time_left, 0.0)
	_lbl_time.add_theme_color_override("font_color", t_col)

func _finish() -> void:
	if _done:
		return
	_done = true
	_lbl_hint.visible = false
	var pct     : float  = float(_matches) / float(TOTAL_PAIRS)
	var success : bool   = pct >= 0.60
	var bonus   : float  = pct * float(_job.get("reward", 200)) * 0.5
	var en_bon  : float  = 0.0
	if pct >= 0.875:
		en_bon = 8.0
	elif pct >= 0.625:
		en_bon = 4.0
	var grade  : String = "S" if pct >= 0.9 else ("A" if pct >= 0.75 else ("B" if pct >= 0.6 else ("C" if pct >= 0.4 else "D")))
	var gcol   : Color  = C_YEL if grade == "S" else (C_PURP if grade in ["A","B"] else C_DIM)
	var flavor : String = "ความจำแม่นเหมือนคอมพิวเตอร์!" if success else "ลืมไปบ้าง แต่ยังพอจำสิ่งสำคัญได้"
	_show_result(grade, gcol, _matches, TOTAL_PAIRS, bonus, en_bon, flavor, success)

func _show_result(grade, gcol, matched, total, bonus, en_bon, flavor, success) -> void:
	for c in _cards: c.btn.disabled = true
	var ov := ColorRect.new(); ov.color = Color(0,0,0,0.72)
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(ov)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -270; panel.offset_right = 270
	panel.offset_top = -195; panel.offset_bottom = 195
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
	var ls := Label.new(); ls.text = "จับคู่ %d / %d คู่" % [matched, total]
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

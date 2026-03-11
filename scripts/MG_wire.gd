extends CanvasLayer
## MG_wire.gd — Wire Connect  (งานซ่อมไฟ / ติดตั้ง / แฮก)
## คลิก port ซ้าย แล้วคลิก port ขวาที่ตรงสี เพื่อต่อสาย

signal completed(result: Dictionary)

const C_BG   : Color = Color(0.03, 0.04, 0.09, 1.0)
const C_CYAN : Color = Color(0.15, 0.85, 1.0,  1.0)
const C_DIM  : Color = Color(0.5,  0.5,  0.55, 1.0)
const C_YEL  : Color = Color(1.0,  0.92, 0.12, 1.0)
const C_GRN  : Color = Color(0.12, 1.0,  0.45, 1.0)

const WIRE_COLORS : Array[Color] = [
	Color(1.0,  0.18, 0.55, 1.0),   ## Pink
	Color(0.15, 0.85, 1.0,  1.0),   ## Cyan
	Color(1.0,  0.92, 0.12, 1.0),   ## Yellow
	Color(0.12, 1.0,  0.45, 1.0),   ## Green
	Color(0.65, 0.15, 1.0,  1.0),   ## Purple
]
const PORT_COUNT : int   = 5
const TIME_LIMIT : float = 45.0

var _job      : Dictionary = {}
var _done     : bool  = false
var _time_left: float = TIME_LIMIT
var _connections: Dictionary = {}   ## left_idx → right_idx
var _order    : Array[int]   = [0,1,2,3,4]
var _selected : int   = -1   ## left port selected
var _mouse_pos: Vector2 = Vector2.ZERO
var _fb_timer : float = 0.0

## Port positions (calculated in _ready)
var _left_ports  : Array[Vector2] = []
var _right_ports : Array[Vector2] = []
const PORT_R : float = 18.0

var _canvas    : Control
var _lbl_name  : Label
var _lbl_time  : Label
var _lbl_conn  : Label
var _lbl_fb    : Label
var _lbl_hint  : Label

func _ready() -> void:
	layer = 10
	_build_ui()

func setup(job: Dictionary) -> void:
	_job = job
	_lbl_name.text = job.get("name", "ซ่อม/ติดตั้ง")
	_lbl_hint.text = job.get("minigame_hint", "🔌 คลิก port ซ้าย → port ขวาที่ตรงสี")
	## Shuffle right ports
	_order = [0,1,2,3,4]; _order.shuffle()
	_update_hud()

func _build_ui() -> void:
	var bg := ColorRect.new(); bg.color = C_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(bg)

	_canvas = Control.new()
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_on_draw)
	_canvas.gui_input.connect(_on_canvas_input)
	add_child(_canvas)

	## Header
	var hdr := ColorRect.new(); hdr.color = Color(0,0,0,0.45)
	hdr.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hdr.offset_bottom = 58; add_child(hdr)

	var chip := _make_chip("🔌 WIRE", C_YEL)
	chip.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	chip.offset_left = 16; chip.offset_top = 12
	chip.offset_right = 155; chip.offset_bottom = 44; add_child(chip)

	_lbl_name = Label.new()
	_lbl_name.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_lbl_name.offset_top = 13; _lbl_name.offset_bottom = 46
	_lbl_name.add_theme_font_size_override("font_size", 20)
	_lbl_name.add_theme_color_override("font_color", C_YEL)
	_lbl_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; add_child(_lbl_name)

	_lbl_time = Label.new()
	_lbl_time.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_lbl_time.offset_right = -16; _lbl_time.offset_top = 14
	_lbl_time.offset_left = -180; _lbl_time.offset_bottom = 46
	_lbl_time.add_theme_font_size_override("font_size", 16)
	_lbl_time.add_theme_color_override("font_color", C_DIM)
	_lbl_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; add_child(_lbl_time)

	_lbl_conn = Label.new()
	_lbl_conn.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_lbl_conn.offset_top = 60; _lbl_conn.offset_bottom = 84
	_lbl_conn.add_theme_font_size_override("font_size", 15)
	_lbl_conn.add_theme_color_override("font_color", C_GRN)
	_lbl_conn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; add_child(_lbl_conn)

	_lbl_fb = Label.new()
	_lbl_fb.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_lbl_fb.offset_left = -200; _lbl_fb.offset_right = 200
	_lbl_fb.offset_top  = -200; _lbl_fb.offset_bottom = -140
	_lbl_fb.add_theme_font_size_override("font_size", 28)
	_lbl_fb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_fb.modulate.a = 0.0; add_child(_lbl_fb)

	## Hint
	var hint_bg := ColorRect.new(); hint_bg.color = Color(0,0,0,0.4)
	hint_bg.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint_bg.offset_top = -52; hint_bg.offset_bottom = -8; add_child(hint_bg)
	_lbl_hint = Label.new()
	_lbl_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_lbl_hint.offset_top = -50; _lbl_hint.offset_bottom = -10
	_lbl_hint.add_theme_font_size_override("font_size", 13)
	_lbl_hint.add_theme_color_override("font_color", C_DIM)
	_lbl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; add_child(_lbl_hint)

func _process(delta: float) -> void:
	if _done: return
	_time_left -= delta
	if _time_left <= 0:
		_finish()
	if _fb_timer > 0:
		_fb_timer -= delta
		_lbl_fb.modulate.a = clampf(_fb_timer * 3.0, 0.0, 1.0)
	_update_hud()
	_canvas.queue_redraw()

func _on_canvas_input(event: InputEvent) -> void:
	if _done: return
	## Track mouse position for drag-wire drawing
	if event is InputEventMouseMotion:
		_mouse_pos = (event as InputEventMouseMotion).position
		return
	if not event is InputEventMouseButton: return
	if not (event as InputEventMouseButton).pressed: return
	var mp := (event as InputEventMouseButton).position
	## Check left ports
	for i in range(PORT_COUNT):
		if _left_ports.size() > i and mp.distance_to(_left_ports[i]) <= PORT_R + 6:
			_selected = i
			_lbl_fb.text = ""; _lbl_fb.modulate.a = 0.0
			return
	## Check right ports (only if a left port is selected)
	if _selected >= 0:
		for i in range(PORT_COUNT):
			if _right_ports.size() > i and mp.distance_to(_right_ports[i]) <= PORT_R + 6:
				var right_wire_color := _order[i]   ## which color this right port is
				if right_wire_color == _selected:
					_connections[_selected] = i
					_lbl_fb.text = "✔  CONNECTED"
					_lbl_fb.add_theme_color_override("font_color", C_GRN)
					_lbl_fb.modulate.a = 1.0; _fb_timer = 0.7
					_selected = -1
					if _connections.size() >= PORT_COUNT:
						_finish()
				else:
					_lbl_fb.text = "✘  WRONG PORT"
					_lbl_fb.add_theme_color_override("font_color", WIRE_COLORS[_selected])
					_lbl_fb.modulate.a = 1.0; _fb_timer = 0.8
					_selected = -1
				return
	## Deselect if click elsewhere
	_selected = -1

func _on_draw() -> void:
	var vp  := _canvas.size
	var cx  := vp.x * 0.5
	var cy  := vp.y * 0.5 + 10.0
	var spacing : float = 90.0
	var col_lx  := cx - 240.0
	var col_rx  := cx + 240.0
	var start_y := cy - (PORT_COUNT - 1) * spacing * 0.5

	## Recalculate positions
	_left_ports.clear(); _right_ports.clear()
	for i in range(PORT_COUNT):
		var ly := start_y + i * spacing
		var ry := start_y + _order[i] * spacing
		_left_ports.append(Vector2(col_lx, ly))
		_right_ports.append(Vector2(col_rx, ry))

	## Background panel
	_canvas.draw_rect(Rect2(col_lx - 36, start_y - 50,  72, (PORT_COUNT - 1) * spacing + 100),
		Color(C_YEL, 0.06), true)
	_canvas.draw_rect(Rect2(col_rx - 36, start_y - 50,  72, (PORT_COUNT - 1) * spacing + 100),
		Color(C_YEL, 0.06), true)

	## Connected wires
	for li in _connections:
		var ri : int = _connections[li]
		var lp := _left_ports[li]
		var rp := _right_ports[ri]
		var wc := WIRE_COLORS[li]
		## Bezier-ish (3-segment)
		var mx := (lp.x + rp.x) * 0.5
		_canvas.draw_line(lp, Vector2(mx, lp.y), Color(wc, 0.8), 3.5)
		_canvas.draw_line(Vector2(mx, lp.y), Vector2(mx, rp.y), Color(wc, 0.8), 3.5)
		_canvas.draw_line(Vector2(mx, rp.y), rp, Color(wc, 0.8), 3.5)
		## Glow
		_canvas.draw_line(lp, Vector2(mx, lp.y), Color(wc, 0.2), 8.0)
		_canvas.draw_line(Vector2(mx, rp.y), rp, Color(wc, 0.2), 8.0)

	## Active dragging wire
	if _selected >= 0 and _selected < _left_ports.size():
		var lp := _left_ports[_selected]
		var wc := WIRE_COLORS[_selected]
		var mx := (lp.x + _mouse_pos.x) * 0.5
		_canvas.draw_line(lp, Vector2(mx, lp.y), Color(wc, 0.55), 2.5)
		_canvas.draw_line(Vector2(mx, lp.y), Vector2(mx, _mouse_pos.y), Color(wc, 0.55), 2.5)
		_canvas.draw_line(Vector2(mx, _mouse_pos.y), _mouse_pos, Color(wc, 0.55), 2.5)

	## Left ports
	for i in range(PORT_COUNT):
		var p := _left_ports[i]
		var wc := WIRE_COLORS[i]
		var connected := _connections.has(i)
		var selected  := (_selected == i)
		## Glow
		if selected:
			_canvas.draw_circle(p, PORT_R + 10, Color(wc, 0.25))
		_canvas.draw_circle(p, PORT_R + 4, Color(wc, 0.15))
		_canvas.draw_circle(p, PORT_R,     Color(wc, 0.85 if not connected else 0.4))
		if connected:
			_canvas.draw_arc(p, PORT_R, 0, TAU, 32, C_GRN, 3.0)
		## Label L
		_canvas.draw_string(ThemeDB.fallback_font, Vector2(p.x + PORT_R + 8, p.y + 6),
			"L%d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(wc, 0.7))

	## Right ports
	for i in range(PORT_COUNT):
		var p  := _right_ports[i]
		var ci := _order[i]   ## which color belongs here
		var wc := WIRE_COLORS[ci]
		var connected := (i in _connections.values())
		_canvas.draw_circle(p, PORT_R + 4, Color(wc, 0.15))
		_canvas.draw_circle(p, PORT_R,     Color(wc, 0.85 if not connected else 0.4))
		if connected:
			_canvas.draw_arc(p, PORT_R, 0, TAU, 32, C_GRN, 3.0)
		## Label R
		_canvas.draw_string(ThemeDB.fallback_font, Vector2(p.x - PORT_R - 36, p.y + 6),
			"R%d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(wc, 0.7))

	## Time bar
	var bar_y := vp.y - 56.0
	_canvas.draw_rect(Rect2(0, bar_y, vp.x, 5), Color(0.12, 0.12, 0.12, 0.8))
	var t_pct := clampf(_time_left / TIME_LIMIT, 0.0, 1.0)
	var bc    := C_GRN if t_pct > 0.4 else (C_YEL if t_pct > 0.2 else Color(1.0, 0.18, 0.18))
	_canvas.draw_rect(Rect2(0, bar_y, vp.x * t_pct, 5), bc)

func _update_hud() -> void:
	_lbl_conn.text = "เชื่อมต่อแล้ว %d / %d สาย" % [_connections.size(), PORT_COUNT]
	var t_col := C_GRN if _time_left > 20 else (C_YEL if _time_left > 10 else Color(1.0, 0.18, 0.18))
	_lbl_time.text = "⏱ %.0fs" % maxf(_time_left, 0.0)
	_lbl_time.add_theme_color_override("font_color", t_col)

func _finish() -> void:
	if _done:
		return
	_done = true
	_lbl_hint.visible = false
	var conn    : int    = _connections.size()
	var pct     : float  = float(conn) / float(PORT_COUNT)
	var success : bool   = conn >= 3
	var bonus   : float  = pct * float(_job.get("reward", 300)) * 0.45
	var en_bon  : float  = 8.0 if conn == PORT_COUNT else 0.0
	var grade   : String = "S" if conn == PORT_COUNT else ("A" if conn >= 4 else ("B" if conn == 3 else ("C" if conn == 2 else "D")))
	var gcol    : Color  = C_YEL if grade == "S" else (C_CYAN if grade in ["A","B"] else C_DIM)
	var flavor  : String = "วงจรสมบูรณ์ ระบบออนไลน์แล้ว!" if success else "สายหลักยังต่ออยู่ งานยังพอไป"
	_show_result(grade, gcol, conn, bonus, en_bon, flavor, success)

func _show_result(grade, gcol, conn, bonus, en_bon, flavor, success) -> void:
	var ov := ColorRect.new(); ov.color = Color(0,0,0,0.72)
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(ov)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -270; panel.offset_right = 270
	panel.offset_top = -195; panel.offset_bottom = 195
	var ps := StyleBoxFlat.new(); ps.bg_color = Color(0.04, 0.05, 0.10, 0.97)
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
	var ls := Label.new(); ls.text = "ต่อสายได้ %d / %d สาย" % [conn, PORT_COUNT]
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

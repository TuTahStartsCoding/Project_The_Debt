extends CanvasLayer
## DebugPanel.gd — กด F1 เปิด/ปิด | ใช้เฉพาะ dev เท่านั้น

var _visible: bool = false
var _panel: Panel

func _ready() -> void:
	layer = 200  ## เหนือทุกอย่าง
	_build_ui()
	visible = false

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):  ## F1 หรือ ESC
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_F1:
		_visible = not _visible
		visible = _visible

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.7)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	_panel = Panel.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	_panel.custom_minimum_size = Vector2(260, 400)
	_panel.offset_left   = 10
	_panel.offset_top    = -200
	_panel.offset_right  = 270
	_panel.offset_bottom = 200
	add_child(_panel)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.10, 0.16, 0.97)
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_left = 10
	style.corner_radius_bottom_right = 10
	style.border_width_left = 2
	style.border_width_right = 2
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.border_color = Color(0.3, 0.8, 1.0, 0.6)
	_panel.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 8)
	vbox.offset_left = 12; vbox.offset_top = 12
	vbox.offset_right = -12; vbox.offset_bottom = -12
	_panel.add_child(vbox)

	var title := Label.new()
	title.text = "🛠 DEBUG PANEL  [F1]"
	title.add_theme_color_override("font_color", Color(0.3, 0.9, 1.0))
	title.add_theme_font_size_override("font_size", 15)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var sep := HSeparator.new(); vbox.add_child(sep)

	_add_btn(vbox, "✅ WIN — Clear all debt",       Color(0.2, 0.9, 0.4), _trigger_win)
	_add_btn(vbox, "💀 LOSE — Energy = 0",          Color(1.0, 0.3, 0.3), _trigger_lose_energy)
	_add_btn(vbox, "⏰ LOSE — Last day + 1",        Color(1.0, 0.6, 0.1), _trigger_lose_time)
	_add_btn(vbox, "⚡ Energy → 10%",               Color(0.9, 0.9, 0.2), _set_low_energy)
	_add_btn(vbox, "💰 Money +$5000",               Color(0.4, 0.8, 1.0), _add_money)
	_add_btn(vbox, "📅 Skip to next day",           Color(0.6, 0.6, 1.0), _skip_day)
	_add_btn(vbox, "🏨 Open Hotel prompt",          Color(0.2, 0.8, 0.8), _open_hotel)
	_add_btn(vbox, "🔄 Reset game",                 Color(0.7, 0.7, 0.7), _reset_game)

	var sep2 := HSeparator.new(); vbox.add_child(sep2)

	var lbl_hint := Label.new()
	lbl_hint.text = "กด F1 เพื่อปิด"
	lbl_hint.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
	lbl_hint.add_theme_font_size_override("font_size", 12)
	lbl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(lbl_hint)

func _add_btn(parent: VBoxContainer, text: String, color: Color, callback: Callable) -> void:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(0, 38)
	btn.add_theme_font_size_override("font_size", 13)
	var s := StyleBoxFlat.new()
	s.bg_color = color.darkened(0.4)
	s.corner_radius_top_left = 6
	s.corner_radius_top_right = 6
	s.corner_radius_bottom_left = 6
	s.corner_radius_bottom_right = 6
	btn.add_theme_stylebox_override("normal", s)
	var sh := StyleBoxFlat.new()
	sh.bg_color = color.darkened(0.2)
	sh.corner_radius_top_left = 6
	sh.corner_radius_top_right = 6
	sh.corner_radius_bottom_left = 6
	sh.corner_radius_bottom_right = 6
	btn.add_theme_stylebox_override("hover", sh)
	btn.add_theme_color_override("font_color", Color(1, 1, 1))
	btn.pressed.connect(callback)
	parent.add_child(btn)

## ─── ACTIONS ────────────────────────────────────────────────────────────────

func _trigger_win() -> void:
	GameManager.debt_remaining = 0.0
	GameManager.debt_paid = GameManager.total_debt
	GameManager.money_changed.emit()
	visible = false
	_visible = false
	StyleHelper.go("res://scenes/VictoryScene.tscn")

func _trigger_lose_energy() -> void:
	GameManager.energy = 0.0
	GameManager.money_changed.emit()
	visible = false
	_visible = false
	StyleHelper.go("res://scenes/LoseSceneEnergy.tscn")

func _trigger_lose_time() -> void:
	GameManager.current_day = GameManager.max_days + 1
	GameManager.day_changed.emit()
	visible = false
	_visible = false
	StyleHelper.go("res://scenes/LoseSceneTime.tscn")

func _set_low_energy() -> void:
	GameManager.energy = GameManager.max_energy * 0.10
	GameManager.money_changed.emit()

func _add_money() -> void:
	GameManager.money += 5000.0
	GameManager.money_changed.emit()

func _skip_day() -> void:
	GameManager.rest()
	visible = false
	_visible = false

func _open_hotel() -> void:
	visible = false
	_visible = false
	## หา MainGame แล้วเรียก _open_hotel_prompt โดยตรง
	var main := get_tree().get_nodes_in_group("main_game")
	if main.size() > 0 and main[0].has_method("_open_hotel_prompt"):
		main[0]._open_hotel_prompt()

func _reset_game() -> void:
	GameManager.reset_game()
	visible = false
	_visible = false
	StyleHelper.go("res://scenes/MainMenu.tscn")

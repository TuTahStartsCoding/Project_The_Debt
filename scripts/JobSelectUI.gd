extends CanvasLayer
## JobSelectUI.gd — Updated: แสดง minigame_hint ในการ์ดงาน
## FIX: แสดงสถานะ "หมดงานวันนี้" เมื่อ jobs array ว่างหรือครบ daily limit

signal job_chosen(job: Dictionary)
signal cancelled

func setup(jobs: Array[Dictionary]) -> void:
	StyleHelper.style_panel($Root/BgPanel, Color(0.07, 0.10, 0.18, 0.97), 16)
	$Root/BgPanel/VBox/HeaderRow/LblDay.text    = GameManager.get_day_string()
	$Root/BgPanel/VBox/HeaderRow/LblEnergy.text = " ⚡ %.0f%%" % GameManager.get_energy_percent()

	var job_row: HBoxContainer = $Root/BgPanel/VBox/JobRow
	for child in job_row.get_children():
		child.queue_free()

	if jobs.is_empty() or GameManager.is_daily_limit_reached():
		job_row.add_child(_make_no_jobs_panel())
	else:
		for j in jobs:
			job_row.add_child(_make_job_card(j))

	StyleHelper.style_btn_cyan($Root/BgPanel/VBox/BtnCancel)
	$Root/BgPanel/VBox/BtnCancel.pressed.connect(func() -> void: cancelled.emit())

func _make_no_jobs_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size   = Vector2(0, 170)

	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.08, 0.10, 0.18, 1.0)
	for corner in ["corner_radius_top_left","corner_radius_top_right","corner_radius_bottom_left","corner_radius_bottom_right"]:
		s.set(corner, 12)
	s.border_width_left   = 2; s.border_width_right  = 2
	s.border_width_top    = 2; s.border_width_bottom = 2
	s.border_color = Color(0.5, 0.3, 0.1, 0.6)
	s.content_margin_left  = 20; s.content_margin_right  = 20
	s.content_margin_top   = 20; s.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", s)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vbox)

	var icon_lbl := Label.new()
	icon_lbl.text = "🌙"
	icon_lbl.add_theme_font_size_override("font_size", 48)
	icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(icon_lbl)

	var title_lbl := Label.new()
	title_lbl.text = "ทำงานครบทุกประเภทแล้ววันนี้"
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.75, 0.3, 1.0))
	title_lbl.add_theme_font_size_override("font_size", 20)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = "ไปพักที่โรงแรมและกลับมาพรุ่งนี้\nจะมีงานใหม่รอ 6 ประเภท"
	desc_lbl.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7, 1.0))
	desc_lbl.add_theme_font_size_override("font_size", 15)
	desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(desc_lbl)

	var done_types := GameManager._minigame_types_done_today
	if done_types.size() > 0:
		var type_labels := {
			"rhythm": "🎵 จังหวะ", "delivery": "🚗 ส่งของ",
			"memory": "🧠 จำและจับคู่", "wire": "🔌 ต่อสาย",
			"stealth": "👁 ลับๆ", "reaction": "⚡ ตอบสนอง"
		}
		var done_text := "เสร็จแล้ว: "
		var parts: Array[String] = []
		for t in done_types:
			parts.append(type_labels.get(t, t))
		done_text += "  ".join(parts)
		var done_lbl := Label.new()
		done_lbl.text = done_text
		done_lbl.add_theme_color_override("font_color", Color(0.4, 0.85, 0.4, 1.0))
		done_lbl.add_theme_font_size_override("font_size", 12)
		done_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		done_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(done_lbl)

	return panel

func _make_job_card(j: Dictionary) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size   = Vector2(0, 170)

	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.09, 0.13, 0.22, 1.0)
	for corner in ["corner_radius_top_left","corner_radius_top_right","corner_radius_bottom_left","corner_radius_bottom_right"]:
		s.set(corner, 12)
	s.border_width_left   = 2
	s.border_width_right  = 2
	s.border_width_top    = 2
	s.border_width_bottom = 2
	s.border_color = Color(0.26, 0.55, 0.85, 0.5)
	s.content_margin_left   = 12
	s.content_margin_right  = 12
	s.content_margin_top    = 10
	s.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", s)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	panel.add_child(vbox)

	var lbl_name := Label.new()
	lbl_name.text = j["name"]
	lbl_name.add_theme_color_override("font_color", Color(0.3, 0.85, 1.0, 1.0))
	lbl_name.add_theme_font_size_override("font_size", 17)
	lbl_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(lbl_name)

	var stats := Label.new()
	stats.text = "$%d  ·  %dh  ·  −%d%% ⚡" % [j["reward"], j["hours"], j["energy_cost"]]
	stats.add_theme_color_override("font_color", Color(0.9, 0.9, 0.65, 1.0))
	stats.add_theme_font_size_override("font_size", 14)
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(stats)

	var flavor := Label.new()
	flavor.text = j.get("flavor", j["desc"])
	flavor.add_theme_color_override("font_color", Color(0.70, 0.70, 0.70, 1.0))
	flavor.add_theme_font_size_override("font_size", 12)
	flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	flavor.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(flavor)

	if j.has("minigame_hint"):
		var mg_sep := HSeparator.new()
		var sep_style := StyleBoxFlat.new()
		sep_style.bg_color = Color(0.3, 0.85, 1.0, 0.2)
		mg_sep.add_theme_stylebox_override("separator", sep_style)
		vbox.add_child(mg_sep)

		var mg_lbl := Label.new()
		mg_lbl.text = j["minigame_hint"]
		mg_lbl.add_theme_color_override("font_color", Color(0.6, 0.95, 0.45, 1.0))
		mg_lbl.add_theme_font_size_override("font_size", 12)
		mg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(mg_lbl)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	## FIX: แสดงสถานะพลังงานบนปุ่มแทนการปิดปุ่ม
	var enough_energy: bool = GameManager.energy >= float(j.get("energy_cost", 0))
	var btn := Button.new()
	btn.text = "รับงาน →" if enough_energy else "⚡ พลังงานน้อย — รับงานต่อ?"
	btn.disabled = false
	btn.custom_minimum_size = Vector2(0, 36)
	btn.add_theme_font_size_override("font_size", 15)
	StyleHelper.style_btn_cyan(btn)
	var captured_j := j
	btn.pressed.connect(func() -> void: job_chosen.emit(captured_j))
	vbox.add_child(btn)
	return panel
	
	### FIX: ปิดปุ่มถ้าพลังงานไม่พอ
	#var enough_energy: bool = GameManager.energy >= float(j.get("energy_cost", 0))
	#var btn := Button.new()
	#btn.text = "รับงาน →" if enough_energy else "พลังงานไม่พอ"
	#btn.disabled = not enough_energy
	#btn.custom_minimum_size = Vector2(0, 36)
	#btn.add_theme_font_size_override("font_size", 15)
	#StyleHelper.style_btn_cyan(btn)
	#if enough_energy:
		#var captured_j := j
		#btn.pressed.connect(func() -> void: job_chosen.emit(captured_j))
	#vbox.add_child(btn)
#
	#return panel

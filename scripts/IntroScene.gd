extends Control
## IntroScene.gd — Story intro + tutorial (updated for minigame system)

var _ready_to_proceed: bool = false

func _ready() -> void:
	## อัปเดตข้อความตาม difficulty ที่เลือกไว้
	_refresh_text()
	get_tree().create_timer(1.2).timeout.connect(func() -> void: _ready_to_proceed = true)

func _refresh_text() -> void:
	var diff := GameManager.game_difficulty
	var debt_str := ""
	var days_str := ""
	var interest_str := ""
	match diff:
		"easy":
			debt_str    = "[color=#ff6b6b]฿3,000[/color]"
			days_str    = "[color=#ffd93d]9 วัน[/color]"
			interest_str = "2%"
		"hard":
			debt_str    = "[color=#ff6b6b]฿10,000[/color]"
			days_str    = "[color=#ffd93d]5 วัน[/color]"
			interest_str = "9%"
		_:  ## normal
			debt_str    = "[color=#ff6b6b]฿6,000[/color]"
			days_str    = "[color=#ffd93d]7 วัน[/color]"
			interest_str = "5%"

	$Panel/VBox/StoryBody.text = (
"""[color=#dddddd]ในมหานคร Neo-Bangkok ปี 2087 ที่แสงนีออนไม่เคยดับ
เจ้าตื่นขึ้นมาพบว่าตัวเองแบกหนี้ %s
มรดกที่ลุงทิ้งไว้จากดีลใต้ดินที่ล้มเหลว

เจ้าหนี้ให้เวลาเพียง %s เท่านั้น  ไม่มีการผ่อนผัน
หนี้บวกดอกเบี้ย [color=#ff6b6b]%s ต่อวัน[/color] ยิ่งรอนาน ยิ่งหนักขึ้น

ออกไปเดินบนถนนที่เปียกฝน  หางาน  บริหาร[color=#6bcb77]พลังงาน[/color]ให้ดี
ทำงานหนักเกินไป — ร่างกายพัง  ช้าเกินไป — หนี้ท่วม

[color=#ffd93d]━━━ วิธีเล่น ━━━[/color]
[color=#4ecdc4]WASD / ลูกศร[/color]  —  เดิน
[color=#4ecdc4]E[/color]  —  โต้ตอบกับ NPC และโรงแรม

เดินไปหา [color=#ffaa00]NPC[/color] กด [color=#4ecdc4]E[/color] เพื่อรับงาน
ก่อนรับงานทุกครั้ง จะต้องผ่าน [color=#ff6b6b]มินิเกม[/color] ที่ตรงกับงาน:
  🎵 งานแบกของ — กดตามจังหวะ
  🚗 งานส่งของ / ขับรถ — หลบสิ่งกีดขวาง
  🧠 งานสอน / ดูแล — จำและจับคู่
  🔌 งานซ่อม / ติดตั้ง — ต่อสายไฟ
  👁 งานลับ — จับจังหวะ
  ⚡ งานยาม — ความเร็ว Reaction

ยิ่งเล่นมินิเกมได้ดี ยิ่งได้[color=#6bcb77]โบนัสเงิน[/color]และ[color=#6bcb77]พลังงาน[/color]เพิ่ม!
เดินกลับ [color=#00f5e9]โรงแรม[/color] กด [color=#4ecdc4]E[/color] เพื่อพักข้ามวัน[/color]""" % [debt_str, days_str, interest_str]
	)

func _unhandled_input(event: InputEvent) -> void:
	if not _ready_to_proceed:
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_proceed()
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		_proceed()

func _proceed() -> void:
	_ready_to_proceed = false
	StyleHelper.go("res://scenes/MainGame.tscn")

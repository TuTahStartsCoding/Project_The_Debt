extends Control
## VictoryScene.gd — FIXED: ใช้ node path ตรงกับ VictoryScene.tscn จริง
## .tscn มี: BG, VBox/LblTitle, VBox/BtnReturn, VBox/LblSub
## ไม่มี $Panel — script เก่าหา $Panel ผิด

func _ready() -> void:
	## Style background — BG เป็น ColorRect ใช้ .color โดยตรง
	$BG.color = Color(0.05, 0.14, 0.10, 1.0)

	## Style button
	StyleHelper.style_btn_cyan($VBox/BtnReturn)

	## แสดงผลสรุป — ใส่ text ลงใน LblSub (บรรทัดล่างสุด)
	$VBox/LblSub.text = (
		"Total paid: $%.0f   ·   Cleared in %d days" % [
			GameManager.debt_paid,
			GameManager.current_day - 1
		]
	)

	## กลับ MainMenu
	$VBox/BtnReturn.pressed.connect(_on_return_pressed)

func _on_return_pressed() -> void:
	GameManager.reset_game()
	StyleHelper.go("res://scenes/MainMenu.tscn")

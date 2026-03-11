extends Node
## MiniGameManager — Autoload Singleton
## ใช้เปิดมินิเกมที่ตรงกับงาน พร้อม dip-to-black transition เหมือน StyleHelper.go()

signal minigame_completed(result: Dictionary)

## ─── JOB → MINIGAME MAP ──────────────────────────────────────────────────────
const JOB_MINIGAME_MAP: Dictionary = {
	1:  "rhythm",    # แบกของท่าเรือ
	17: "rhythm",    # แบกของในตลาด
	2:  "delivery",  # ส่งพัสดุด่วน
	19: "delivery",  # รับส่งผู้โดยสาร
	20: "memory",    # ดูแลเด็ก
	31: "memory",    # สอนพิเศษ
	21: "wire",      # ซ่อมคอมพิวเตอร์
	22: "wire",      # ติดตั้งกล้องวงจรปิด
	28: "stealth",   # สอดแนมให้จ้าง
	29: "stealth",   # ขนยาเถื่อน
	27: "reaction",  # ทำงานให้เจ้าหนี้
	30: "reaction",  # ยามคุมฝูงชน
}
const DEFAULT_TYPE: String = "rhythm"

## ─── FADE OVERLAY ────────────────────────────────────────────────────────────
const FADE_DURATION: float = 0.25
var _overlay: ColorRect = null
var _tween_overlay: Tween = null

var _active_scene: Node = null
var _callback: Callable
var _pending_job: Dictionary = {}

func _ready() -> void:
	_ensure_overlay()

func _ensure_overlay() -> void:
	if _overlay != null and is_instance_valid(_overlay):
		return
	var cv := CanvasLayer.new()
	cv.layer = 120   ## below StyleHelper (128) แต่เหนือทุกอย่าง
	add_child(cv)
	_overlay = ColorRect.new()
	_overlay.color = Color(0.0, 0.0, 0.0, 0.0)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_child(_overlay)

## ─── PUBLIC API ──────────────────────────────────────────────────────────────
func launch(job: Dictionary, callback: Callable) -> void:
	_callback = callback
	_pending_job = job
	## Fade to black → spawn minigame → fade in
	_fade_out(func() -> void: _spawn_minigame())

func _fade_out(after: Callable) -> void:
	_ensure_overlay()
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	if _tween_overlay != null:
		_tween_overlay.kill()
	_tween_overlay = create_tween()
	_tween_overlay.tween_property(_overlay, "color", Color(0, 0, 0, 1.0), FADE_DURATION)
	_tween_overlay.tween_callback(after)

func _fade_in() -> void:
	_ensure_overlay()
	if _tween_overlay != null:
		_tween_overlay.kill()
	_tween_overlay = create_tween()
	_tween_overlay.tween_property(_overlay, "color", Color(0, 0, 0, 0.0), FADE_DURATION)
	_tween_overlay.tween_callback(func() -> void: _overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE)

func _spawn_minigame() -> void:
	var jid: int = _pending_job.get("id", 0)
	var mg_type: String = JOB_MINIGAME_MAP.get(jid, DEFAULT_TYPE)
	var path := "res://scenes/minigames/MG_%s.tscn" % mg_type

	if not ResourceLoader.exists(path):
		path = "res://scenes/minigames/MG_rhythm.tscn"

	var scene = load(path).instantiate()
	get_tree().root.add_child(scene)
	_active_scene = scene

	## ✅ รอให้ scene เข้า tree และ viewport พร้อมก่อน
	await get_tree().process_frame
	await get_tree().process_frame

	scene.setup(_pending_job)

	await get_tree().create_timer(0.05).timeout
	_fade_in()
	scene.completed.connect(_on_completed, CONNECT_ONE_SHOT)

func _on_completed(result: Dictionary) -> void:
	## Fade out → destroy → fade in (back to game)
	_fade_out(func() -> void:
		if is_instance_valid(_active_scene):
			_active_scene.queue_free()
			_active_scene = null
		await get_tree().create_timer(0.05).timeout
		_fade_in()
		minigame_completed.emit(result)
		if _callback.is_valid():
			_callback.call(result)
	)

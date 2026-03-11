extends Node2D
## MainGame.gd — Master controller
## FIXED (v3):
##   - ใช้ GameManager.do_job() แทน complete_job() ที่ไม่มีอยู่จริง
##   - ใช้ GameManager.pay_debt(amount) ส่ง amount เสมอ
##   - ใช้ MiniGameManager.launch() และ signal ที่ถูกต้อง
##   - _resolve_nodes() รองรับ "world" lowercase
##   - _connect_npc_signals() ใช้ call_deferred
##   - flow ตรงกับ original MainGame: dialogue → job_select → minigame → money_spend

enum State { EXPLORE, DIALOGUE, JOB_SELECT, MINIGAME, JOB_RESULT, HOTEL_PROMPT, SLEEP, TRANSITIONING }
var _state: State = State.EXPLORE

var _near_npc: CharacterBody2D = null
var _near_hotel: bool = false
var _active_ui: Node = null
var _last_result: Dictionary = {}
var _last_job: Dictionary = {}

var _player: CharacterBody2D = null
var _camera: Camera2D        = null
var _hud: CanvasLayer        = null
var _bar_energy: ProgressBar = null
var _bar_debt: ProgressBar   = null
var _bar_paid: ProgressBar   = null
var _lbl_debt_val: Label     = null
var _lbl_paid_val: Label     = null
var _lbl_money: Label        = null
var _lbl_time: Label         = null
var _lbl_day: Label          = null
var _tooltip: PanelContainer = null
var _lbl_tooltip: Label      = null
var _hotel_area: Area2D      = null
var _hotel_hint: Label       = null

func _ready() -> void:
	add_to_group("main_game")
	_resolve_nodes()
	_style_hud()
	## รอ 1 frame ให้ NPC เรียก _ready() และ add_to_group("npc") ก่อน
	call_deferred("_connect_npc_signals")
	if _hotel_area != null:
		_hotel_area.body_entered.connect(_on_hotel_entered)
		_hotel_area.body_exited.connect(_on_hotel_exited)
	else:
		push_warning("MainGame: HotelArea not found. ตรวจ World.tscn มี HotelBuilding/HotelArea ไหม")
	if _tooltip != null:   _tooltip.visible   = false
	if _hotel_hint != null: _hotel_hint.visible = false
	_update_hud()
	GameManager.day_changed.connect(_on_day_changed)
	GameManager.time_changed.connect(_update_hud)
	GameManager.money_changed.connect(_update_hud)

## ─── NODE RESOLUTION ────────────────────────────────────────────────────────
func _resolve_nodes() -> void:
	_camera = get_node_or_null("Camera2D") as Camera2D

	## Player: ลอง uppercase → lowercase → group fallback
	_player = get_node_or_null("World/Player") as CharacterBody2D
	if _player == null:
		_player = get_node_or_null("world/Player") as CharacterBody2D
	if _player == null:
		_player = get_node_or_null("Player") as CharacterBody2D
	if _player == null:
		var players := get_tree().get_nodes_in_group("player")
		if players.size() > 0:
			_player = players[0] as CharacterBody2D
	if _player == null:
		push_warning("MainGame: Player ไม่พบ! ตรวจ World.tscn มี Player node ไหม")

	## HUD
	_hud = get_node_or_null("HUD") as CanvasLayer
	if _hud == null:
		var p := "res://scenes/HUD.tscn"
		if ResourceLoader.exists(p):
			_hud = load(p).instantiate() as CanvasLayer
			add_child(_hud)

	if _hud != null:
		_bar_energy   = _hud.get_node_or_null("HUDControl/LeftPanel/BarEnergy")  as ProgressBar
		_bar_debt     = _hud.get_node_or_null("HUDControl/LeftPanel/BarDebt")    as ProgressBar
		_bar_paid     = _hud.get_node_or_null("HUDControl/LeftPanel/BarPaid")    as ProgressBar
		_lbl_debt_val = _hud.get_node_or_null("HUDControl/LeftPanel/LblDebtVal") as Label
		_lbl_paid_val = _hud.get_node_or_null("HUDControl/LeftPanel/LblPaidVal") as Label
		_lbl_money    = _hud.get_node_or_null("HUDControl/LeftPanel/LblMoney")   as Label
		_lbl_time     = _hud.get_node_or_null("HUDControl/LeftPanel/LblTime")    as Label
		_lbl_day      = _hud.get_node_or_null("HUDControl/LeftPanel/LblDay")     as Label
		_tooltip      = _hud.get_node_or_null("HUDControl/Tooltip")              as PanelContainer
		_lbl_tooltip  = _hud.get_node_or_null("HUDControl/Tooltip/LblTooltip")  as Label

	## Hotel: ลอง uppercase → lowercase → group fallback
	_hotel_area = get_node_or_null("World/HotelBuilding/HotelArea") as Area2D
	if _hotel_area == null:
		_hotel_area = get_node_or_null("world/HotelBuilding/HotelArea") as Area2D
	if _hotel_area == null:
		var areas := get_tree().get_nodes_in_group("hotel_area")
		if areas.size() > 0:
			_hotel_area = areas[0] as Area2D

	_hotel_hint = get_node_or_null("World/HotelBuilding/HotelHint") as Label
	if _hotel_hint == null:
		_hotel_hint = get_node_or_null("world/HotelBuilding/HotelHint") as Label

func _process(_delta: float) -> void:
	if _camera != null and _player != null:
		_camera.global_position = _player.global_position

## ─── HUD ────────────────────────────────────────────────────────────────────
func _update_hud() -> void:
	if _bar_energy   != null: _bar_energy.value   = GameManager.get_energy_percent()
	if _bar_debt     != null: _bar_debt.value     = GameManager.get_debt_percent()
	if _bar_paid     != null: _bar_paid.value     = GameManager.get_paid_percent()
	if _lbl_debt_val != null: _lbl_debt_val.text  = "หนี้  $%.0f" % GameManager.debt_remaining
	if _lbl_paid_val != null: _lbl_paid_val.text  = "จ่ายแล้ว  $%.0f" % GameManager.debt_paid
	if _lbl_money    != null: _lbl_money.text     = "เงินสด  $%.0f" % GameManager.money
	if _lbl_time     != null: _lbl_time.text      = GameManager.get_time_string()
	if _lbl_day      != null: _lbl_day.text       = GameManager.get_day_string()

func _style_hud() -> void:
	pass

## ─── NPC SIGNALS ────────────────────────────────────────────────────────────
func _connect_npc_signals() -> void:
	var npcs := get_tree().get_nodes_in_group("npc")
	if npcs.is_empty():
		push_warning("MainGame: ไม่พบ NPC ใน group 'npc'")
	for npc in npcs:
		if npc.has_signal("player_entered") and not npc.player_entered.is_connected(_on_npc_entered):
			npc.player_entered.connect(_on_npc_entered)
		if npc.has_signal("player_exited") and not npc.player_exited.is_connected(_on_npc_exited):
			npc.player_exited.connect(_on_npc_exited)

func _on_npc_entered(npc: CharacterBody2D) -> void:
	_near_npc = npc
	_show_tooltip("[ E ] คุย")

func _on_npc_exited(_npc: CharacterBody2D) -> void:
	_near_npc = null
	_hide_tooltip()

func _on_hotel_entered(_body: Node2D) -> void:
	_near_hotel = true
	if _hotel_hint != null: _hotel_hint.visible = true
	_show_tooltip("[ E ] พัก")

func _on_hotel_exited(_body: Node2D) -> void:
	_near_hotel = false
	if _hotel_hint != null: _hotel_hint.visible = false
	_hide_tooltip()

func _show_tooltip(text: String) -> void:
	if _lbl_tooltip != null: _lbl_tooltip.text = text
	if _tooltip     != null: _tooltip.visible  = true

func _hide_tooltip() -> void:
	if _tooltip != null: _tooltip.visible = false

## ─── INPUT ──────────────────────────────────────────────────────────────────
func _unhandled_input(event: InputEvent) -> void:
	if _state == State.MINIGAME:
		return
	if not event.is_action_pressed("interact"):
		return
	match _state:
		State.EXPLORE:
			if _near_npc != null:
				_start_dialogue(_near_npc)
			elif _near_hotel:
				_open_hotel_prompt()
		State.DIALOGUE:
			_advance_dialogue()

## ─── MIDNIGHT ───────────────────────────────────────────────────────────────
func _on_day_changed() -> void:
	_update_hud()
	var cond := GameManager.check_condition()
	if   cond == "win":       _go_win()
	elif cond == "lose_time": _go_lose("time")

## ─── DIALOGUE ───────────────────────────────────────────────────────────────
func _start_dialogue(npc: CharacterBody2D) -> void:
	_set_state(State.DIALOGUE)
	if _player != null: _player.set_locked(true)
	_hide_tooltip()
	GameManager.pause_clock()
	var ui := preload("res://scenes/DialogueUI.tscn").instantiate()
	_open_ui(ui)

	var npc_color: Color = Color(0.7, 0.15, 0.15, 1.0)
	if npc.has_method("get_npc_color"):
		npc_color = npc.get_npc_color()

	## ดึง dialogue lines
	var dialogue_lines: Array[String] = []
	if npc.has_method("get_job_dialogue"):
		var raw: Array = npc.get_job_dialogue(GameManager.get_today_jobs())
		for line in raw:
			dialogue_lines.append(str(line))
	elif npc.has_method("get_dialogue"):
		var raw: Array = npc.get_dialogue()
		for line in raw:
			dialogue_lines.append(str(line))
	else:
		dialogue_lines = ["..."]

	var npc_name: String = "NPC"
	if npc.has_method("get_npc_name"):
		npc_name = npc.get_npc_name()
	elif "npc_display_name" in npc:
		npc_name = npc.npc_display_name

	ui.setup(npc_name, dialogue_lines, npc_color)

func _advance_dialogue() -> void:
	if _active_ui == null:
		return
	if _active_ui.try_advance():
		_close_active_ui()
		_open_job_select()

## ─── JOB SELECT ─────────────────────────────────────────────────────────────
func _open_job_select() -> void:
	_set_state(State.JOB_SELECT)
	var ui := preload("res://scenes/JobSelectUI.tscn").instantiate()
	_open_ui(ui)
	ui.setup(GameManager.get_today_jobs())
	ui.job_chosen.connect(_on_job_chosen)
	ui.cancelled.connect(_on_cancelled)

func _on_job_chosen(job: Dictionary) -> void:
	_close_active_ui()
	_last_job = job
	_set_state(State.MINIGAME)
	MiniGameManager.launch(job, _on_minigame_done)

func _on_cancelled() -> void:
	_close_active_ui()
	if _player != null: _player.set_locked(false)
	GameManager.resume_clock()
	_set_state(State.EXPLORE)

## ─── MINIGAME DONE ──────────────────────────────────────────────────────────
func _on_minigame_done(mg_result: Dictionary) -> void:
	## FIX: ใช้ do_job() ซึ่งมีอยู่จริงใน GameManager
	_last_result = GameManager.do_job(_last_job)

	## ใส่ bonus จาก minigame performance
	var bonus_money: float = mg_result.get("bonus_money", 0.0)
	if bonus_money > 0.0:
		GameManager.money += bonus_money
		_last_result["money_earned"] = _last_result.get("money_earned", 0.0) + bonus_money
		_last_result["bonus_from_minigame"] = bonus_money
		GameManager.money_changed.emit()
	var energy_bonus: float = mg_result.get("energy_bonus", 0.0)
	if energy_bonus > 0.0:
		GameManager.energy = minf(GameManager.max_energy, GameManager.energy + energy_bonus)

	_last_result["minigame_flavor"]  = mg_result.get("flavor", "")
	_last_result["minigame_grade"]   = mg_result.get("grade", "")
	_last_result["minigame_success"] = mg_result.get("success", true)

	_update_hud()
	if GameManager.check_condition() == "lose_energy":
		GameManager.resume_clock()
		_go_lose("energy")
		return
	_open_money_spend()

## ─── MONEY SPEND ─────────────────────────────────────────────────────────────
func _open_money_spend() -> void:
	_set_state(State.JOB_RESULT)
	var spend_path := "res://scenes/MoneySpendUI.tscn"
	if ResourceLoader.exists(spend_path):
		var ui: Node = load(spend_path).instantiate()
		_open_ui(ui)
		ui.setup(_last_result)
		ui.chose_save.connect(_on_chose_save)
		ui.chose_pay_all.connect(_on_chose_pay_all)
		ui.chose_pay_partial.connect(_on_chose_pay_partial)
		ui.chose_buy_food.connect(_on_chose_buy_food)
		ui.chose_more_work.connect(_on_chose_more_work)
	else:
		## fallback ใช้ JobDescriptionUI
		var ui := preload("res://scenes/JobDescriptionUI.tscn").instantiate()
		_open_ui(ui)
		ui.setup(_last_result)
		ui.chose_save.connect(_on_chose_save)
		ui.chose_pay.connect(_on_chose_pay_all)
		ui.chose_more_work.connect(_on_chose_more_work)

func _on_chose_save() -> void:
	GameManager.save_money()
	_close_active_ui()
	_update_hud()
	if _player != null: _player.set_locked(false)
	GameManager.resume_clock()
	_set_state(State.EXPLORE)

func _on_chose_pay_all() -> void:
	## FIX: pay_debt() ต้องการ amount — ส่ง money ทั้งหมด
	GameManager.pay_debt(GameManager.money)
	_close_active_ui()
	_update_hud()
	var cond := GameManager.check_condition()
	if cond == "win":        _go_win();              return
	if cond == "lose_energy": _go_lose("energy");    return
	if _player != null: _player.set_locked(false)
	GameManager.resume_clock()
	_set_state(State.EXPLORE)

func _on_chose_pay_partial() -> void:
	## FIX: pay_debt_partial() ส่งครึ่งหนึ่ง
	GameManager.pay_debt_partial(GameManager.money * 0.5)
	_close_active_ui()
	_update_hud()
	var cond := GameManager.check_condition()
	if cond == "win": _go_win(); return
	if _player != null: _player.set_locked(false)
	GameManager.resume_clock()
	_set_state(State.EXPLORE)

func _on_chose_buy_food(item_index: int) -> void:
	GameManager.buy_food(item_index)
	_close_active_ui()
	_update_hud()
	if _player != null: _player.set_locked(false)
	GameManager.resume_clock()
	_set_state(State.EXPLORE)

func _on_chose_more_work() -> void:
	_close_active_ui()
	if GameManager.energy <= 5.0:
		GameManager.resume_clock()
		_go_lose("energy")
		return
	_open_job_select()

## ─── HOTEL PROMPT ───────────────────────────────────────────────────────────
func _open_hotel_prompt() -> void:
	_set_state(State.HOTEL_PROMPT)
	if _player != null: _player.set_locked(true)
	_hide_tooltip()
	GameManager.pause_clock()
	var ui := preload("res://scenes/HotelPromptUI.tscn").instantiate()
	_open_ui(ui)
	ui.chose_rest.connect(_on_chose_rest)
	ui.chose_cancel.connect(_on_hotel_cancel)

func _on_chose_rest() -> void:
	_close_active_ui()
	_do_rest()

func _on_hotel_cancel() -> void:
	_close_active_ui()
	if _player != null: _player.set_locked(false)
	GameManager.resume_clock()
	_set_state(State.EXPLORE)

## ─── SLEEP ──────────────────────────────────────────────────────────────────
func _do_rest() -> void:
	_set_state(State.SLEEP)
	var data: Dictionary = GameManager.rest()
	var sleep := preload("res://scenes/SleepScene.tscn").instantiate()
	@warning_ignore("incompatible_ternary")
	var sleep_parent: Node = _hud if _hud != null else self
	sleep_parent.add_child(sleep)
	sleep.setup(data)
	sleep.continue_pressed.connect(_on_sleep_done.bind(sleep))

func _on_sleep_done(sleep_node: Node) -> void:
	sleep_node.queue_free()
	_update_hud()
	match GameManager.check_condition():
		"win":         _go_win()
		"lose_time":   _go_lose("time")
		"lose_energy": _go_lose("energy")
		_:
			if _player != null: _player.set_locked(false)
			GameManager.resume_clock()
			_set_state(State.EXPLORE)

## ─── TRANSITIONS ────────────────────────────────────────────────────────────
func _go_win() -> void:
	_set_state(State.TRANSITIONING)
	GameManager.pause_clock()
	StyleHelper.go("res://scenes/VictoryScene.tscn")

func _go_lose(reason: String) -> void:
	_set_state(State.TRANSITIONING)
	GameManager.pause_clock()
	if reason == "energy":
		StyleHelper.go("res://scenes/LoseSceneEnergy.tscn")
	else:
		StyleHelper.go("res://scenes/LoseSceneTime.tscn")

## ─── UI HELPERS ─────────────────────────────────────────────────────────────
func _open_ui(ui: Node) -> void:
	if _active_ui != null:
		_active_ui.queue_free()
	add_child(ui)
	_active_ui = ui

func _close_active_ui() -> void:
	if _active_ui != null:
		_active_ui.queue_free()
		_active_ui = null

func _set_state(s: State) -> void:
	_state = s

extends CharacterBody2D
## Player — Top-down movement. Uses "player" group for Area2D detection.
## Input actions: move_left, move_right, move_up, move_down  (ตาม project.godot)

const SPEED: float = 130.0
var locked: bool = false
var _last_dir: String = "down"

func _ready() -> void:
	add_to_group("player")

func _physics_process(_delta: float) -> void:
	if locked:
		velocity = Vector2.ZERO
		move_and_slide()
		_play_animation(Vector2.ZERO)
		return
	var dir := Vector2(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_up",   "move_down")
	)
	velocity = dir.normalized() * SPEED if dir.length_squared() > 0.0 else Vector2.ZERO
	move_and_slide()
	_play_animation(dir)

func _play_animation(dir: Vector2) -> void:
	var anim := $AnimatedSprite2D
	if dir == Vector2.ZERO:
		var idle_anim: String = _last_dir + "_idle"
		if anim.sprite_frames and anim.sprite_frames.has_animation(idle_anim):
			anim.play(idle_anim)
		else:
			anim.stop()
		return
	if abs(dir.x) >= abs(dir.y):
		if dir.x > 0:
			_last_dir = "right"
			anim.play("right_walk")
		else:
			_last_dir = "left"
			anim.play("left_walk")
	else:
		if dir.y < 0:
			_last_dir = "up"
			anim.play("up_walk")
		else:
			_last_dir = "down"
			anim.play("down_walk")

func set_locked(val: bool) -> void:
	locked = val
	if val:
		velocity = Vector2.ZERO

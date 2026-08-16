class_name FighterController
extends CharacterBody2D

signal animation_state_changed(state: StringName)
signal landed
signal blink_started(origin: Vector2, destination: Vector2, facing: float)

const ANIMATION_IDLE := &"idle"
const ANIMATION_RUN := &"run"
const ANIMATION_JUMP := &"jump"
const ANIMATION_ATTACK := &"attack"
const ANIMATION_BLINK := &"blink"
const ANIMATION_KNEEL := &"kneel"

const ATTACK_IDLE := &"idle"
const ATTACK_ACTIVE := &"active"
const ATTACK_RECOVERY := &"recovery"
const ATTACK_STEP_VISUAL_FRAMES := [0, 1, 2, 1, 0, 1]
const ATTACK_STEP_DURATIONS := [2, 2, 2, 2, 3, 4]
const ATTACK_STEP_STRIKES := [0, -1, 1, -1, 2, -1]

@export var move_speed := 260.0
@export var gravity_acceleration := 1400.0
@export var jump_speed := 520.0
@export var blink_distance := 120.0
@export var blink_duration := 0.2
@export var attack_damage := 10
@export var attack_knockback := Vector2(220.0, -80.0)

var _control_enabled := false
var _move_left_pressed := false
var _move_right_pressed := false
var _jump_requested := false
var _animation_state := ANIMATION_IDLE
var _one_shot_action_remaining := 0.0
var _persistent_action := StringName()
var _horizontal_bounds := Vector2(-INF, INF)
var _facing := 1.0
var _attack_requested := false
var _attack_phase := ATTACK_IDLE
var _attack_step := 0
var _attack_step_frame := 0
var _attack_strike_index := -1
var _hit_target_ids: Dictionary = {}
var _jump_in_progress := false

@onready var _attack_hitbox: Area2D = $AttackHitbox
@onready var _speech_bubble: FighterDialogue = $SpeechBubble


func set_control_enabled(enabled: bool) -> void:
	if enabled:
		release_input()
	_control_enabled = enabled
	if not enabled:
		release_input()


func release_input() -> void:
	_move_left_pressed = false
	_move_right_pressed = false
	_jump_requested = false
	_attack_requested = false
	_one_shot_action_remaining = 0.0
	_persistent_action = StringName()
	velocity.x = 0.0
	_cancel_attack()


func get_animation_state() -> StringName:
	return _animation_state


func set_dialogue_enabled(enabled: bool) -> void:
	_speech_bubble.set_dialogue_enabled(enabled)


func is_dialogue_enabled() -> bool:
	return _speech_bubble.is_dialogue_enabled()


func get_attack_phase() -> StringName:
	return _attack_phase


func get_attack_visual_frame() -> int:
	if _attack_phase == ATTACK_IDLE:
		return 0
	return ATTACK_STEP_VISUAL_FRAMES[_attack_step]


func get_attack_strike_index() -> int:
	return _attack_strike_index if _attack_phase == ATTACK_ACTIVE else -1


func get_gameplay_width() -> float:
	var collision := $CollisionShape2D as CollisionShape2D
	var rectangle := collision.shape as RectangleShape2D
	if rectangle == null:
		return 0.0
	return rectangle.size.x * absf(scale.x)


func set_horizontal_bounds(left: float, right: float) -> void:
	_horizontal_bounds = Vector2(minf(left, right), maxf(left, right))
	position.x = clampf(position.x, _horizontal_bounds.x, _horizontal_bounds.y)


func _input(event: InputEvent) -> void:
	if not _control_enabled or not event is InputEventKey:
		return

	var key_event := event as InputEventKey
	match key_event.physical_keycode:
		KEY_A:
			_move_left_pressed = key_event.pressed
			if key_event.pressed:
				_cancel_expression_action()
		KEY_D:
			_move_right_pressed = key_event.pressed
			if key_event.pressed:
				_cancel_expression_action()
		KEY_SPACE:
			if key_event.pressed and not key_event.echo:
				_cancel_expression_action()
				_jump_requested = true
		KEY_K:
			if key_event.pressed and not key_event.echo and _attack_phase == ATTACK_IDLE:
				_start_blink_action()
		KEY_L:
			if (
				key_event.pressed
				and not key_event.echo
				and _attack_phase == ATTACK_IDLE
				and is_on_floor()
			):
				_toggle_kneel_action()
		KEY_J:
			if key_event.pressed and not key_event.echo:
				_cancel_expression_action()
				_attack_requested = true


func _physics_process(delta: float) -> void:
	var direction := float(int(_move_right_pressed) - int(_move_left_pressed))
	if not is_zero_approx(direction) and _attack_phase == ATTACK_IDLE:
		_facing = signf(direction)

	if _control_enabled and _attack_requested and _can_start_attack():
		_start_attack()
	_attack_requested = false

	velocity.x = (
		direction * move_speed
		if (
			_control_enabled
			and _attack_phase == ATTACK_IDLE
			and _persistent_action.is_empty()
			and not _is_blink_active()
		)
		else 0.0
	)
	if not is_on_floor():
		velocity.y += gravity_acceleration * delta
	elif velocity.y > 0.0:
		velocity.y = 0.0

	if _control_enabled and _jump_requested and is_on_floor() and _attack_phase == ATTACK_IDLE:
		velocity.y = -jump_speed
		_jump_in_progress = true
	_jump_requested = false
	move_and_slide()
	if _jump_in_progress and is_on_floor():
		_jump_in_progress = false
		landed.emit()
	position.x = clampf(position.x, _horizontal_bounds.x, _horizontal_bounds.y)
	_attack_hitbox.position.x = _facing * 48.0
	_advance_attack()
	_advance_one_shot_action(delta)
	_update_locomotion_animation()


func _update_locomotion_animation() -> void:
	if _attack_phase != ATTACK_IDLE:
		_set_animation_state(ANIMATION_ATTACK)
		return

	if not _persistent_action.is_empty():
		_set_animation_state(_persistent_action)
		return

	if _one_shot_action_remaining > 0.0:
		return

	if not is_on_floor():
		_set_animation_state(ANIMATION_JUMP)
	elif not is_zero_approx(velocity.x):
		_set_animation_state(ANIMATION_RUN)
	else:
		_set_animation_state(ANIMATION_IDLE)


func _start_one_shot_action(state: StringName, duration: float) -> void:
	_persistent_action = StringName()
	_one_shot_action_remaining = maxf(0.0, duration)
	_set_animation_state(state)


func _start_blink_action() -> void:
	if _is_blink_active():
		return

	var direction := float(int(_move_right_pressed) - int(_move_left_pressed))
	if is_zero_approx(direction):
		direction = -_facing
	else:
		_facing = signf(direction)

	_cancel_expression_action()
	velocity.x = 0.0
	var origin := global_position
	position.x = clampf(
		position.x + direction * blink_distance,
		_horizontal_bounds.x,
		_horizontal_bounds.y
	)
	blink_started.emit(origin, global_position, _facing)
	_start_one_shot_action(ANIMATION_BLINK, blink_duration)


func _is_blink_active() -> bool:
	return _animation_state == ANIMATION_BLINK and _one_shot_action_remaining > 0.0


func _toggle_kneel_action() -> void:
	_one_shot_action_remaining = 0.0
	if _persistent_action == ANIMATION_KNEEL:
		_persistent_action = StringName()
	else:
		_persistent_action = ANIMATION_KNEEL
	_set_animation_state(
		ANIMATION_IDLE if _persistent_action.is_empty() else _persistent_action
	)


func _cancel_expression_action() -> void:
	_persistent_action = StringName()
	_one_shot_action_remaining = 0.0


func _advance_one_shot_action(delta: float) -> void:
	if _one_shot_action_remaining <= 0.0:
		return
	_one_shot_action_remaining = maxf(0.0, _one_shot_action_remaining - delta)


func _can_start_attack() -> bool:
	return _attack_phase == ATTACK_IDLE and is_on_floor()


func _start_attack() -> void:
	_cancel_expression_action()
	_enter_attack_step(0)
	_set_animation_state(ANIMATION_ATTACK)


func _advance_attack() -> void:
	if _attack_phase == ATTACK_IDLE:
		return

	if _attack_phase == ATTACK_ACTIVE:
		_apply_attack_hits()

	_attack_step_frame += 1
	if _attack_step_frame >= ATTACK_STEP_DURATIONS[_attack_step]:
		_enter_attack_step(_attack_step + 1)


func _enter_attack_step(step: int) -> void:
	if step >= ATTACK_STEP_VISUAL_FRAMES.size():
		_attack_phase = ATTACK_IDLE
		_attack_step = 0
		_attack_step_frame = 0
		_attack_strike_index = -1
		_hit_target_ids.clear()
		return

	_attack_step = step
	_attack_step_frame = 0
	_attack_strike_index = ATTACK_STEP_STRIKES[_attack_step]
	_attack_phase = ATTACK_ACTIVE if _attack_strike_index >= 0 else ATTACK_RECOVERY
	# A target may be hit once by each punch, never repeatedly within one punch.
	if _attack_phase == ATTACK_ACTIVE:
		_hit_target_ids.clear()


func _cancel_attack() -> void:
	if _attack_phase == ATTACK_IDLE:
		return

	_attack_phase = ATTACK_IDLE
	_attack_step = 0
	_attack_step_frame = 0
	_attack_strike_index = -1
	_hit_target_ids.clear()
	_update_locomotion_animation()


func _apply_attack_hits() -> void:
	for hurtbox in _attack_hitbox.get_overlapping_areas():
		var target := hurtbox.get_parent()
		if not target.has_method("receive_hit"):
			continue

		var target_id := target.get_instance_id()
		if _hit_target_ids.has(target_id):
			continue

		_hit_target_ids[target_id] = true
		target.receive_hit(
			attack_damage,
			Vector2(_facing * attack_knockback.x, attack_knockback.y)
		)


func _set_animation_state(state: StringName) -> void:
	if _animation_state == state:
		return

	_animation_state = state
	animation_state_changed.emit(_animation_state)

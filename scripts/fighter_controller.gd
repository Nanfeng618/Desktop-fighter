class_name FighterController
extends CharacterBody2D

signal animation_state_changed(state: StringName)
signal landed

const ANIMATION_IDLE := &"idle"
const ANIMATION_RUN := &"run"
const ANIMATION_JUMP := &"jump"
const ANIMATION_ATTACK := &"attack"
const ANIMATION_KOWTOW := &"kowtow"
const ANIMATION_LAUGH := &"laugh"
const ANIMATION_LOOK_AROUND := &"look_around"
const ANIMATION_DOZE := &"doze"
const ANIMATION_FAN_FILE := &"fan_file"

const ATTACK_IDLE := &"idle"
const ATTACK_ACTIVE := &"active"
const ATTACK_RECOVERY := &"recovery"
const ATTACK_STEP_VISUAL_FRAMES := [0, 1, 2, 1, 0, 1]
const ATTACK_STEP_DURATIONS := [2, 2, 2, 2, 3, 4]
const ATTACK_STEP_STRIKES := [0, -1, 1, -1, 2, -1]

@export var move_speed := 260.0
@export var gravity_acceleration := 1400.0
@export var jump_speed := 520.0
@export var laugh_duration := 1.2
@export var autonomous_delay_min := 4.0
@export var autonomous_delay_max := 9.0
@export var look_around_duration := 1.4
@export var doze_duration := 2.2
@export var fan_file_duration := 1.8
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
var _autonomous_enabled := false
var _autonomous_wait_remaining := 0.0
var _autonomous_action_active := false
var _random := RandomNumberGenerator.new()
var _jump_in_progress := false

@onready var _attack_hitbox: Area2D = $AttackHitbox


func _ready() -> void:
	_random.randomize()


func set_control_enabled(enabled: bool) -> void:
	if enabled:
		_disable_autonomous_behavior()
		release_input()
	_control_enabled = enabled
	if not enabled:
		release_input()


func set_autonomous_enabled(enabled: bool) -> void:
	if not enabled:
		_disable_autonomous_behavior()
		return

	_control_enabled = false
	release_input()
	_autonomous_enabled = true
	_schedule_next_autonomous_action()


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
				_toggle_kowtow_action()
		KEY_L:
			if key_event.pressed and not key_event.echo and _attack_phase == ATTACK_IDLE:
				_start_one_shot_action(ANIMATION_LAUGH, laugh_duration)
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
		if _control_enabled and _attack_phase == ATTACK_IDLE and _persistent_action.is_empty()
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
	_advance_one_shot_and_autonomous_actions(delta)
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


func _toggle_kowtow_action() -> void:
	_one_shot_action_remaining = 0.0
	if _persistent_action == ANIMATION_KOWTOW:
		_persistent_action = StringName()
	else:
		_persistent_action = ANIMATION_KOWTOW
	_set_animation_state(
		ANIMATION_IDLE if _persistent_action.is_empty() else _persistent_action
	)


func _cancel_expression_action() -> void:
	_persistent_action = StringName()
	_one_shot_action_remaining = 0.0
	_autonomous_action_active = false


func _advance_one_shot_and_autonomous_actions(delta: float) -> void:
	if _one_shot_action_remaining > 0.0:
		_one_shot_action_remaining = maxf(0.0, _one_shot_action_remaining - delta)
		if _one_shot_action_remaining > 0.0:
			return
		if _autonomous_action_active:
			_autonomous_action_active = false
			_schedule_next_autonomous_action()

	if (
		not _autonomous_enabled
		or _autonomous_action_active
		or not _persistent_action.is_empty()
		or _attack_phase != ATTACK_IDLE
		or not is_on_floor()
	):
		return

	_autonomous_wait_remaining = maxf(0.0, _autonomous_wait_remaining - delta)
	if is_zero_approx(_autonomous_wait_remaining):
		_start_random_autonomous_action()


func _start_random_autonomous_action() -> void:
	var state := ANIMATION_LOOK_AROUND
	var duration := look_around_duration
	match _random.randi_range(0, 2):
		1:
			state = ANIMATION_DOZE
			duration = doze_duration
		2:
			state = ANIMATION_FAN_FILE
			duration = fan_file_duration

	_start_one_shot_action(state, duration)
	_autonomous_action_active = true


func _schedule_next_autonomous_action() -> void:
	var minimum := minf(autonomous_delay_min, autonomous_delay_max)
	var maximum := maxf(autonomous_delay_min, autonomous_delay_max)
	_autonomous_wait_remaining = _random.randf_range(maxf(0.0, minimum), maxf(0.0, maximum))


func _disable_autonomous_behavior() -> void:
	_autonomous_enabled = false
	_autonomous_wait_remaining = 0.0
	if _autonomous_action_active:
		_cancel_expression_action()
		_update_locomotion_animation()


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

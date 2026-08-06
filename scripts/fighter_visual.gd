extends Node2D

const BASE_COLOR := Color(0.976471, 0.596078, 0.239216, 1.0)
const ANIMATION_IDLE := &"idle"
const ANIMATION_RUN := &"run"
const ANIMATION_JUMP := &"jump"
const ANIMATION_ATTACK := &"attack"
const ANIMATION_KOWTOW := &"kowtow"
const ANIMATION_LAUGH := &"laugh"
const ANIMATION_LOOK_AROUND := &"look_around"
const ANIMATION_DOZE := &"doze"
const ANIMATION_FAN_FILE := &"fan_file"

var _fighter: CharacterBody2D
var _animation_state := ANIMATION_IDLE
var _animation_time := 0.0
var _facing := 1.0

@onready var _body: Polygon2D = $Body
@onready var _file_prop: Polygon2D = $FileProp
@onready var _laugh_arms: Node2D = $LaughArms
@onready var _kowtow_arms: Polygon2D = $KowtowArms
@onready var _sleep_mark: Label = $SleepMark
@onready var _eye_left: Polygon2D = $Body/EyeLeft
@onready var _eye_right: Polygon2D = $Body/EyeRight


func _ready() -> void:
	_fighter = get_parent() as CharacterBody2D
	_animation_state = _fighter.get_animation_state()
	_fighter.connect("animation_state_changed", _on_animation_state_changed)


func _process(delta: float) -> void:
	_animation_time += delta
	if absf(_fighter.velocity.x) > 1.0:
		_facing = signf(_fighter.velocity.x)

	_body.color = BASE_COLOR
	_file_prop.hide()
	_laugh_arms.hide()
	_kowtow_arms.hide()
	_sleep_mark.hide()
	_eye_left.position = Vector2.ZERO
	_eye_right.position = Vector2.ZERO
	match _animation_state:
		ANIMATION_RUN:
			_apply_run_pose()
		ANIMATION_JUMP:
			_apply_jump_pose()
		ANIMATION_ATTACK:
			_apply_attack_pose()
		ANIMATION_KOWTOW:
			_apply_kowtow_pose()
		ANIMATION_LAUGH:
			_apply_laugh_pose()
		ANIMATION_LOOK_AROUND:
			_apply_look_around_pose()
		ANIMATION_DOZE:
			_apply_doze_pose()
		ANIMATION_FAN_FILE:
			_apply_fan_file_pose()
		_:
			_apply_idle_pose()


func _apply_idle_pose() -> void:
	var pulse := sin(_animation_time * 3.0)
	position = Vector2(0.0, -absf(pulse) * 1.5)
	rotation = 0.0
	scale = Vector2(_facing * (1.0 + pulse * 0.015), 1.0 - pulse * 0.015)


func _apply_run_pose() -> void:
	var stride := sin(_animation_time * 18.0)
	position = Vector2(0.0, -absf(stride) * 3.0)
	rotation = _facing * stride * 0.055
	scale = Vector2(_facing * 1.04, 0.96)


func _apply_jump_pose() -> void:
	position = Vector2.ZERO
	rotation = _facing * 0.1
	scale = Vector2(_facing * 0.9, 1.08)


func _apply_kowtow_pose() -> void:
	var bow := 0.5 + sin(_animation_time * 6.0) * 0.5
	position = Vector2(_facing * 2.0, -14.0 - bow * 2.0)
	rotation = _facing * (0.62 + bow * 0.28)
	scale = Vector2(_facing * 0.76, 0.56)
	_kowtow_arms.show()


func _apply_laugh_pose() -> void:
	var shake := sin(_animation_time * 13.0)
	position = Vector2(-_facing * 4.0, -5.0 - absf(shake))
	rotation = -_facing * (0.28 + shake * 0.025)
	scale = Vector2(_facing * 1.04, 1.02)
	_laugh_arms.show()


func _apply_look_around_pose() -> void:
	var glance := signf(sin(_animation_time * 5.0))
	position = Vector2(0.0, -1.0)
	rotation = glance * 0.025
	scale = Vector2(_facing, 1.0)
	var eye_offset := Vector2(glance * 2.0, 0.0)
	_eye_left.position = eye_offset
	_eye_right.position = eye_offset


func _apply_doze_pose() -> void:
	var nod := 0.5 + sin(_animation_time * 3.2) * 0.5
	position = Vector2(_facing * 1.0, -3.0 - nod)
	rotation = _facing * (0.12 + nod * 0.08)
	scale = Vector2(_facing * 0.96, 0.9)
	_sleep_mark.position = Vector2(16.0, -104.0 - nod * 3.0)
	_sleep_mark.scale = Vector2(_facing, 1.0)
	_sleep_mark.show()


func _apply_fan_file_pose() -> void:
	var fan := sin(_animation_time * 12.0)
	position = Vector2.ZERO
	rotation = -_facing * fan * 0.025
	scale = Vector2(_facing, 1.0)
	_file_prop.position = Vector2(27.0, -52.0)
	_file_prop.rotation = -0.25 + fan * 0.5
	_file_prop.show()


func _apply_attack_pose() -> void:
	_file_prop.show()
	match _fighter.get_attack_phase():
		&"startup":
			position = Vector2(-_facing * 5.0, -2.0)
			rotation = -_facing * 0.14
			scale = Vector2(_facing * 0.94, 1.04)
			_file_prop.position = Vector2(12.0, -50.0)
			_file_prop.rotation = -0.7
		&"active":
			position = Vector2(_facing * 10.0, -1.0)
			rotation = _facing * 0.18
			scale = Vector2(_facing * 1.18, 0.9)
			_file_prop.position = Vector2(38.0, -42.0)
			_file_prop.rotation = 0.55
		_:
			position = Vector2(_facing * 3.0, -1.0)
			rotation = _facing * 0.06
			scale = Vector2(_facing, 1.0)
			_file_prop.position = Vector2(22.0, -48.0)
			_file_prop.rotation = 0.0


func _on_animation_state_changed(state: StringName) -> void:
	_animation_state = state
	_animation_time = 0.0

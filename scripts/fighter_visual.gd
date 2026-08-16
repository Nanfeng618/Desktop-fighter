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
const IDLE_OPEN_ANIMATION := &"idle_open"
const IDLE_BLINK_ANIMATION := &"idle_blink"
const IDLE_BLINK_FPS := 10.0
const IDLE_BLINK_DELAY_MIN := 3.5
const IDLE_BLINK_DELAY_MAX := 7.5
const IDLE_OPEN_PATH := "res://assets/fighter/businessman/idle-blink-v1/businessman-idle-open.png"
const IDLE_CLOSED_PATH := "res://assets/fighter/businessman/idle-blink-v1/businessman-idle-closed.png"
const IDLE_SPRITE_SCALE := 0.26
const JUMP_FRAME_PATH := "res://assets/fighter/businessman/jump-v1/businessman-jump-frame-01.png"
const LANDING_DUST_FRAME_PATHS := [
	"res://assets/fighter/businessman/jump-v1/businessman-landing-dust-frame-01.png",
	"res://assets/fighter/businessman/jump-v1/businessman-landing-dust-frame-02.png",
	"res://assets/fighter/businessman/jump-v1/businessman-landing-dust-frame-03.png",
	"res://assets/fighter/businessman/jump-v1/businessman-landing-dust-frame-04.png",
]
const LANDING_DUST_ANIMATION := &"landing_dust"
const LANDING_DUST_FPS := 12.0
const SPRITE_FLOOR_POSITION := Vector2(0.0, -63.44)
const RUN_FRAME_PATHS := [
	"res://assets/fighter/businessman/run-v1/businessman-run-frame-01.png",
	"res://assets/fighter/businessman/run-v1/businessman-run-frame-02.png",
	"res://assets/fighter/businessman/run-v1/businessman-run-frame-03.png",
	"res://assets/fighter/businessman/run-v1/businessman-run-frame-04.png",
]
const RUN_ANIMATION := &"run_cycle"
const RUN_FPS := 10.0
const ATTACK_FRAME_PATHS := [
	"res://assets/fighter/businessman/attack-triple-v1/businessman-punch-triple-frame-01.png",
	"res://assets/fighter/businessman/attack-triple-v1/businessman-punch-triple-frame-02.png",
	"res://assets/fighter/businessman/attack-triple-v1/businessman-punch-triple-frame-03.png",
]
const ATTACK_ANIMATION := &"triple_punch"

var _fighter: CharacterBody2D
var _animation_state := ANIMATION_IDLE
var _animation_time := 0.0
var _facing := 1.0
var _idle_sprite: AnimatedSprite2D
var _run_sprite: AnimatedSprite2D
var _jump_sprite: Sprite2D
var _attack_sprite: AnimatedSprite2D
var _landing_dust_sprite: AnimatedSprite2D
var _landing_dust_world_position := Vector2.ZERO
var _idle_blink_wait_remaining := 0.0
var _idle_random := RandomNumberGenerator.new()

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
	_idle_random.randomize()
	_idle_sprite = _create_idle_sprite()
	add_child(_idle_sprite)
	_run_sprite = _create_run_sprite()
	add_child(_run_sprite)
	_jump_sprite = _create_jump_sprite()
	add_child(_jump_sprite)
	_attack_sprite = _create_attack_sprite()
	add_child(_attack_sprite)
	_landing_dust_sprite = _create_landing_dust_sprite()
	add_child(_landing_dust_sprite)
	_idle_sprite.animation_finished.connect(_on_idle_sprite_animation_finished)
	_landing_dust_sprite.animation_finished.connect(_on_landing_dust_animation_finished)
	_fighter.landed.connect(_on_fighter_landed)
	_schedule_next_idle_blink()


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
	_set_idle_sprite_enabled(_animation_state == ANIMATION_IDLE)
	_set_run_sprite_enabled(_animation_state == ANIMATION_RUN)
	_set_jump_sprite_enabled(_animation_state == ANIMATION_JUMP)
	_set_attack_sprite_enabled(_animation_state == ANIMATION_ATTACK)
	_body.visible = not (
		_idle_sprite.visible
		or _run_sprite.visible
		or _jump_sprite.visible
		or _attack_sprite.visible
	)
	_advance_idle_blink(delta)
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
	_pin_landing_dust_to_world()


func _create_idle_sprite() -> AnimatedSprite2D:
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	frames.add_animation(IDLE_OPEN_ANIMATION)
	frames.set_animation_loop(IDLE_OPEN_ANIMATION, true)
	frames.add_animation(IDLE_BLINK_ANIMATION)
	frames.set_animation_loop(IDLE_BLINK_ANIMATION, false)
	frames.set_animation_speed(IDLE_BLINK_ANIMATION, IDLE_BLINK_FPS)
	var open_texture := load(IDLE_OPEN_PATH) as Texture2D
	var closed_texture := load(IDLE_CLOSED_PATH) as Texture2D
	if open_texture == null:
		push_error("Missing fighter open-eye idle frame: %s" % IDLE_OPEN_PATH)
	else:
		frames.add_frame(IDLE_OPEN_ANIMATION, open_texture)
	if open_texture == null or closed_texture == null:
		push_error("Missing fighter closed-eye idle frame: %s" % IDLE_CLOSED_PATH)
	else:
		# Open -> closed -> open makes a one-shot blink without code-drawn eyes.
		frames.add_frame(IDLE_BLINK_ANIMATION, open_texture)
		frames.add_frame(IDLE_BLINK_ANIMATION, closed_texture)
		frames.add_frame(IDLE_BLINK_ANIMATION, open_texture)

	var sprite := AnimatedSprite2D.new()
	sprite.name = "IdleSprite"
	sprite.sprite_frames = frames
	# Source frames are 384x512 with the feet baseline at y=500.
	# At 0.26 scale, the source feet baseline (y=500) stays on the
	# controller's y=0 floor line: -(500 - 256) * 0.26 = -63.44.
	sprite.position = SPRITE_FLOOR_POSITION
	sprite.scale = Vector2.ONE * IDLE_SPRITE_SCALE
	sprite.play(IDLE_OPEN_ANIMATION)
	return sprite


func _set_idle_sprite_enabled(enabled: bool) -> void:
	_idle_sprite.visible = enabled
	# FighterVisual's signed X scale already mirrors every child for left-facing.
	# Applying flip_h here would mirror the sprite a second time.
	_idle_sprite.flip_h = false


func _create_run_sprite() -> AnimatedSprite2D:
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	frames.add_animation(RUN_ANIMATION)
	frames.set_animation_loop(RUN_ANIMATION, true)
	frames.set_animation_speed(RUN_ANIMATION, RUN_FPS)
	for frame_path in RUN_FRAME_PATHS:
		var texture := load(frame_path) as Texture2D
		if texture == null:
			push_error("Missing fighter run frame: %s" % frame_path)
			continue
		frames.add_frame(RUN_ANIMATION, texture)

	var sprite := AnimatedSprite2D.new()
	sprite.name = "RunSprite"
	sprite.sprite_frames = frames
	# Run frames use the same 384x512 canvas and y=500 floor baseline as idle.
	sprite.position = SPRITE_FLOOR_POSITION
	sprite.scale = Vector2.ONE * IDLE_SPRITE_SCALE
	sprite.play(RUN_ANIMATION)
	return sprite


func _set_run_sprite_enabled(enabled: bool) -> void:
	_run_sprite.visible = enabled
	# Reuse the approved right-facing run frames through the parent mirror.
	_run_sprite.flip_h = false


func _create_jump_sprite() -> Sprite2D:
	var texture := load(JUMP_FRAME_PATH) as Texture2D
	if texture == null:
		push_error("Missing fighter jump frame: %s" % JUMP_FRAME_PATH)
	var sprite := Sprite2D.new()
	sprite.name = "JumpSprite"
	sprite.texture = texture
	sprite.position = SPRITE_FLOOR_POSITION
	sprite.scale = Vector2.ONE * IDLE_SPRITE_SCALE
	sprite.visible = false
	return sprite


func _set_jump_sprite_enabled(enabled: bool) -> void:
	_jump_sprite.visible = enabled
	# FighterVisual's signed X scale mirrors the approved right-facing frame.
	_jump_sprite.flip_h = false


func _create_landing_dust_sprite() -> AnimatedSprite2D:
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	frames.add_animation(LANDING_DUST_ANIMATION)
	frames.set_animation_loop(LANDING_DUST_ANIMATION, false)
	frames.set_animation_speed(LANDING_DUST_ANIMATION, LANDING_DUST_FPS)
	for frame_path in LANDING_DUST_FRAME_PATHS:
		var texture := load(frame_path) as Texture2D
		if texture == null:
			push_error("Missing fighter landing dust frame: %s" % frame_path)
			continue
		frames.add_frame(LANDING_DUST_ANIMATION, texture)

	var sprite := AnimatedSprite2D.new()
	sprite.name = "LandingDustSprite"
	sprite.sprite_frames = frames
	sprite.animation = LANDING_DUST_ANIMATION
	sprite.position = SPRITE_FLOOR_POSITION
	sprite.scale = Vector2.ONE * IDLE_SPRITE_SCALE
	sprite.z_index = -1
	sprite.visible = false
	return sprite


func _create_attack_sprite() -> AnimatedSprite2D:
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	frames.add_animation(ATTACK_ANIMATION)
	frames.set_animation_loop(ATTACK_ANIMATION, false)
	for frame_path in ATTACK_FRAME_PATHS:
		var texture := load(frame_path) as Texture2D
		if texture == null:
			push_error("Missing fighter triple-punch frame: %s" % frame_path)
			continue
		frames.add_frame(ATTACK_ANIMATION, texture)

	var sprite := AnimatedSprite2D.new()
	sprite.name = "AttackSprite"
	sprite.sprite_frames = frames
	# Attack sources are 432x512 with the feet baseline at y=507.
	# Keep that baseline on the same controller floor line as idle and run.
	sprite.position = Vector2(0.0, -65.26)
	sprite.scale = Vector2.ONE * IDLE_SPRITE_SCALE
	sprite.animation = ATTACK_ANIMATION
	sprite.frame = 0
	sprite.visible = false
	return sprite


func _set_attack_sprite_enabled(enabled: bool) -> void:
	_attack_sprite.visible = enabled
	# FighterVisual's signed X scale mirrors the approved right-facing frames.
	_attack_sprite.flip_h = false


func _advance_idle_blink(delta: float) -> void:
	if _animation_state != ANIMATION_IDLE or _idle_sprite.animation == IDLE_BLINK_ANIMATION:
		return
	_idle_blink_wait_remaining = maxf(0.0, _idle_blink_wait_remaining - delta)
	if is_zero_approx(_idle_blink_wait_remaining):
		_idle_sprite.play(IDLE_BLINK_ANIMATION)


func _schedule_next_idle_blink() -> void:
	_idle_blink_wait_remaining = _idle_random.randf_range(
		IDLE_BLINK_DELAY_MIN,
		IDLE_BLINK_DELAY_MAX
	)


func _on_idle_sprite_animation_finished() -> void:
	if _idle_sprite.animation != IDLE_BLINK_ANIMATION:
		return
	_idle_sprite.play(IDLE_OPEN_ANIMATION)
	_schedule_next_idle_blink()


func _apply_idle_pose() -> void:
	position = Vector2.ZERO
	rotation = 0.0
	scale = Vector2(_facing, 1.0)


func _apply_run_pose() -> void:
	# The approved run artwork already contains stride and airborne motion.
	# Keep its scale uniform so the sprite proportions do not distort.
	position = Vector2.ZERO
	rotation = 0.0
	scale = Vector2(_facing, 1.0)


func _apply_jump_pose() -> void:
	position = Vector2.ZERO
	rotation = 0.0
	scale = Vector2(_facing, 1.0)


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
	position = Vector2.ZERO
	rotation = 0.0
	scale = Vector2(_facing, 1.0)
	_attack_sprite.frame = _fighter.get_attack_visual_frame()


func _on_animation_state_changed(state: StringName) -> void:
	_animation_state = state
	_animation_time = 0.0
	if state == ANIMATION_IDLE:
		_idle_sprite.play(IDLE_OPEN_ANIMATION)
		_schedule_next_idle_blink()


func _on_fighter_landed() -> void:
	_landing_dust_sprite.position = SPRITE_FLOOR_POSITION
	_landing_dust_world_position = _landing_dust_sprite.global_position
	_landing_dust_sprite.visible = true
	_landing_dust_sprite.stop()
	_landing_dust_sprite.frame = 0
	_landing_dust_sprite.play(LANDING_DUST_ANIMATION)


func _pin_landing_dust_to_world() -> void:
	if _landing_dust_sprite.visible:
		_landing_dust_sprite.global_position = _landing_dust_world_position


func _on_landing_dust_animation_finished() -> void:
	if _landing_dust_sprite.animation == LANDING_DUST_ANIMATION:
		_landing_dust_sprite.visible = false

class_name TrainingDummy
extends CharacterBody2D

signal health_changed(current_health: int, max_health: int)

@export var max_health := 100
@export var gravity_acceleration := 1400.0
@export var ground_friction := 900.0

var _current_health := 100
var _flash_remaining := 0.0
var _horizontal_bounds := Vector2(-INF, INF)

@onready var _body: Polygon2D = $Body


func _ready() -> void:
	_current_health = max_health


func get_health() -> int:
	return _current_health


func set_horizontal_bounds(left: float, right: float) -> void:
	_horizontal_bounds = Vector2(minf(left, right), maxf(left, right))
	position.x = clampf(position.x, _horizontal_bounds.x, _horizontal_bounds.y)


func receive_hit(damage: int, knockback: Vector2) -> void:
	_current_health = maxi(0, _current_health - maxi(0, damage))
	velocity = knockback
	_flash_remaining = 0.1
	_body.color = Color.WHITE
	health_changed.emit(_current_health, max_health)


func _physics_process(delta: float) -> void:
	_flash_remaining = maxf(0.0, _flash_remaining - delta)
	if is_zero_approx(_flash_remaining):
		_body.color = Color(0.03, 0.03, 0.04, 1.0)

	if not is_on_floor():
		velocity.y += gravity_acceleration * delta
	elif velocity.y > 0.0:
		velocity.y = 0.0

	if is_on_floor():
		velocity.x = move_toward(velocity.x, 0.0, ground_friction * delta)
	move_and_slide()
	position.x = clampf(position.x, _horizontal_bounds.x, _horizontal_bounds.y)

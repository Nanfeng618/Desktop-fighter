extends SceneTree

const FIGHTER_SCENE := preload("res://scenes/fighter.tscn")
const DUMMY_SCENE := preload("res://scenes/training_dummy.tscn")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _attack_hits_once_during_active_phase()
	await _pausing_during_startup_cancels_the_attack()
	await _special_keys_do_not_extend_attack_recovery()
	await _dummy_bounces_inward_at_horizontal_bounds()
	_finish()


func _attack_hits_once_during_active_phase() -> void:
	var floor := _create_floor(160.0)
	var fighter := FIGHTER_SCENE.instantiate()
	var dummy := DUMMY_SCENE.instantiate()
	root.add_child(fighter)
	root.add_child(dummy)
	fighter.position = Vector2(100.0, 160.0)
	dummy.position = Vector2(170.0, 160.0)
	fighter.set_control_enabled(true)
	await physics_frame
	await physics_frame

	_send_key(KEY_J, true)
	await physics_frame
	await physics_frame
	_send_key(KEY_J, false)
	await _wait_until_attack_starts(fighter)

	_expect(fighter.get_attack_phase() == &"startup", "J 键应让角色进入攻击前摇")
	_expect(dummy.get_health() == 100, "攻击前摇期间训练假人不应受伤")
	await _wait_until_phase_changes(fighter, &"startup")
	_expect(fighter.get_attack_phase() == &"active", "前摇结束后攻击应进入生效阶段")
	_expect(dummy.get_health() == 90, "攻击生效阶段应对训练假人造成一次伤害")
	await _wait_until_phase_changes(fighter, &"active")
	_expect(dummy.get_health() == 90, "同一次攻击不能对同一训练假人重复造成伤害")

	fighter.queue_free()
	dummy.queue_free()
	floor.queue_free()
	await process_frame


func _pausing_during_startup_cancels_the_attack() -> void:
	var floor := _create_floor(160.0)
	var fighter := FIGHTER_SCENE.instantiate()
	var dummy := DUMMY_SCENE.instantiate()
	root.add_child(fighter)
	root.add_child(dummy)
	fighter.position = Vector2(100.0, 160.0)
	dummy.position = Vector2(170.0, 160.0)
	fighter.set_control_enabled(true)
	await physics_frame
	await physics_frame

	_send_key(KEY_J, true)
	await physics_frame
	await physics_frame
	_send_key(KEY_J, false)
	await _wait_until_attack_starts(fighter)
	_expect(fighter.get_attack_phase() == &"startup", "暂停测试应从攻击前摇开始")

	fighter.set_control_enabled(false)
	for _frame in range(12):
		await physics_frame
	_expect(fighter.get_attack_phase() == &"idle", "暂停操控应取消尚未生效的攻击")
	_expect(dummy.get_health() == 100, "暂停后被取消的攻击不能在后台命中")

	fighter.queue_free()
	dummy.queue_free()
	floor.queue_free()
	await process_frame


func _special_keys_do_not_extend_attack_recovery() -> void:
	var floor := _create_floor(160.0)
	var fighter := FIGHTER_SCENE.instantiate()
	root.add_child(fighter)
	fighter.position = Vector2(100.0, 160.0)
	fighter.set_control_enabled(true)
	await physics_frame
	await physics_frame

	_send_key(KEY_J, true)
	await physics_frame
	await physics_frame
	_send_key(KEY_J, false)
	await _wait_until_attack_starts(fighter)
	await _wait_until_phase_changes(fighter, &"startup")
	await _wait_until_phase_changes(fighter, &"active")
	_expect(fighter.get_attack_phase() == &"recovery", "K/L 冲突测试应进入攻击后摇")

	_send_key(KEY_K, true)
	await physics_frame
	await physics_frame
	_send_key(KEY_K, false)
	await _wait_until_phase_changes(fighter, &"recovery")
	await physics_frame
	_expect(fighter.get_animation_state() == &"idle", "攻击期间按 K/L 不应延长或排队占位动画")

	fighter.queue_free()
	floor.queue_free()
	await process_frame


func _dummy_bounces_inward_at_horizontal_bounds() -> void:
	const REQUIRED_CLEARANCE := 64.0
	var floor := _create_floor(160.0)
	var dummy := DUMMY_SCENE.instantiate()
	root.add_child(dummy)
	dummy.set_horizontal_bounds(20.0, 180.0)
	dummy.position = Vector2(179.0, 160.0)
	await physics_frame
	await physics_frame

	dummy.receive_hit(0, Vector2(220.0, 0.0))
	await physics_frame
	_expect(dummy.velocity.x < 0.0, "训练假人撞到右边界后应向左反弹")
	var leftmost_x: float = dummy.position.x
	for _frame in range(90):
		await physics_frame
		leftmost_x = minf(leftmost_x, dummy.position.x)
	_expect(
		leftmost_x <= 180.0 - REQUIRED_CLEARANCE,
		"训练假人的边界回弹距离不应小于角色宽度"
	)

	dummy.position.x = 21.0
	dummy.velocity = Vector2.ZERO
	dummy.receive_hit(0, Vector2(-220.0, 0.0))
	await physics_frame
	_expect(dummy.velocity.x > 0.0, "训练假人撞到左边界后应向右反弹")

	dummy.queue_free()
	floor.queue_free()
	await process_frame


func _wait_until_attack_starts(fighter: Node) -> void:
	for _frame in range(20):
		if fighter.get_attack_phase() != &"idle":
			return
		await physics_frame


func _wait_until_phase_changes(fighter: Node, phase: StringName) -> void:
	for _frame in range(30):
		if fighter.get_attack_phase() != phase:
			return
		await physics_frame


func _create_floor(top_y: float) -> StaticBody2D:
	var floor := StaticBody2D.new()
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(1000.0, 16.0)
	collision.shape = shape
	collision.position = Vector2(500.0, top_y + 8.0)
	floor.add_child(collision)
	root.add_child(floor)
	return floor


func _send_key(physical_keycode: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = physical_keycode
	event.pressed = pressed
	Input.parse_input_event(event)


func _expect(condition: bool, message: String) -> void:
	if condition:
		print("PASS: %s" % message)
	else:
		_failures.append(message)
		push_error("FAIL: %s" % message)


func _finish() -> void:
	if _failures.is_empty():
		print("Combat tests passed.")
		quit(0)
	else:
		push_error("Combat tests failed: %d" % _failures.size())
		quit(1)

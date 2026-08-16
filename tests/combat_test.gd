extends SceneTree

const FIGHTER_SCENE := preload("res://scenes/fighter.tscn")
const DUMMY_SCENE := preload("res://scenes/training_dummy.tscn")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _single_j_runs_three_hit_combo()
	await _pausing_during_combo_cancels_remaining_hits()
	await _special_keys_do_not_extend_or_replace_combo()
	await _dummy_bounces_inward_at_horizontal_bounds()
	_finish()


func _single_j_runs_three_hit_combo() -> void:
	var floor := _create_floor(160.0)
	var fighter := FIGHTER_SCENE.instantiate()
	var dummy := DUMMY_SCENE.instantiate()
	root.add_child(fighter)
	root.add_child(dummy)
	fighter.position = Vector2(100.0, 160.0)
	dummy.position = Vector2(170.0, 160.0)
	fighter.attack_knockback = Vector2.ZERO
	fighter.set_control_enabled(true)
	await physics_frame
	await physics_frame

	_send_key(KEY_J, true)
	await physics_frame
	_send_key(KEY_J, false)
	_expect(fighter.get_attack_phase() == &"active", "J 键应无前摇直接打出第一拳")
	_expect(fighter.get_attack_visual_frame() == 0, "第一拳应使用左手出拳帧")
	_expect(dummy.get_health() == 90, "第一拳应立即对训练假人造成一次伤害")

	var seen_strikes: Array[int] = []
	var seen_hit_frames: Array[int] = []
	for frame_index in range(30):
		if fighter.get_attack_phase() == &"active":
			var strike_index: int = fighter.get_attack_strike_index()
			if not seen_strikes.has(strike_index):
				seen_strikes.append(strike_index)
				seen_hit_frames.append(fighter.get_attack_visual_frame())
		if frame_index == 3:
			# A repeated press during the locked combo must not restart or queue it.
			_send_key(KEY_J, true)
		if frame_index == 4:
			_send_key(KEY_J, false)
		if fighter.get_attack_phase() == &"idle":
			break
		await physics_frame

	_expect(seen_strikes == [0, 1, 2], "按一次 J 应自动完整打出三拳")
	_expect(seen_hit_frames == [0, 2, 0], "三次命中应按左拳、右拳、左拳播放")
	_expect(dummy.get_health() == 70, "三连击应对同一训练假人各命中一次")
	_expect(fighter.get_attack_phase() == &"idle", "三连击结束后攻击状态应回到 idle")
	_expect(fighter.get_animation_state() == &"idle", "三连击结束后角色应回到待机")

	fighter.queue_free()
	dummy.queue_free()
	floor.queue_free()
	await process_frame


func _pausing_during_combo_cancels_remaining_hits() -> void:
	var floor := _create_floor(160.0)
	var fighter := FIGHTER_SCENE.instantiate()
	var dummy := DUMMY_SCENE.instantiate()
	root.add_child(fighter)
	root.add_child(dummy)
	fighter.position = Vector2(100.0, 160.0)
	dummy.position = Vector2(170.0, 160.0)
	fighter.attack_knockback = Vector2.ZERO
	fighter.set_control_enabled(true)
	await physics_frame
	await physics_frame

	_send_key(KEY_J, true)
	await physics_frame
	_send_key(KEY_J, false)
	_expect(fighter.get_attack_phase() == &"active", "暂停测试应从第一拳生效开始")
	_expect(dummy.get_health() == 90, "取消前已经打出的第一拳应保留")

	fighter.set_control_enabled(false)
	for _frame in range(12):
		await physics_frame
	_expect(fighter.get_attack_phase() == &"idle", "暂停操控应立即取消剩余连击")
	_expect(dummy.get_health() == 90, "暂停后剩余两拳不能在后台命中")

	fighter.queue_free()
	dummy.queue_free()
	floor.queue_free()
	await process_frame


func _special_keys_do_not_extend_or_replace_combo() -> void:
	var floor := _create_floor(160.0)
	var fighter := FIGHTER_SCENE.instantiate()
	root.add_child(fighter)
	fighter.position = Vector2(100.0, 160.0)
	fighter.set_control_enabled(true)
	await physics_frame
	await physics_frame

	_send_key(KEY_J, true)
	await physics_frame
	_send_key(KEY_J, false)
	_expect(fighter.get_attack_phase() != &"idle", "K/L 冲突测试应从连击中开始")

	_send_key(KEY_K, true)
	await physics_frame
	_send_key(KEY_K, false)
	_send_key(KEY_L, true)
	await physics_frame
	_send_key(KEY_L, false)
	for _frame in range(20):
		await physics_frame
	_expect(fighter.get_attack_phase() == &"idle", "K/L 不应延长正在自动播放的三连击")
	_expect(fighter.get_animation_state() == &"idle", "攻击期间按 K/L 不应替换或排队动作")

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
	Input.flush_buffered_events()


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

extends SceneTree

const FIGHTER_SCENE := preload("res://scenes/fighter.tscn")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _controlled_fighter_moves_right()
	await _grounded_fighter_can_jump()
	await _jump_lands_once_and_plays_dust()
	await _k_toggles_the_persistent_kowtow_action()
	await _l_plays_one_complete_laugh_action()
	await _autonomous_action_stops_when_control_begins()
	await _fighter_stays_inside_horizontal_bounds()
	_finish()


func _controlled_fighter_moves_right() -> void:
	var floor := _create_floor(100.0)
	var fighter := FIGHTER_SCENE.instantiate()
	root.add_child(fighter)
	fighter.position = Vector2(100.0, 100.0)
	fighter.set_control_enabled(true)

	_send_key(KEY_D, true)
	await physics_frame
	await physics_frame
	_send_key(KEY_D, false)

	_expect(fighter.position.x > 100.0, "启用操控后，D 键应让角色向右移动")
	_expect(fighter.get_animation_state() == &"run", "水平移动时动画状态应为 run")
	fighter.queue_free()
	floor.queue_free()
	await process_frame


func _grounded_fighter_can_jump() -> void:
	var floor := _create_floor(160.0)
	var fighter := FIGHTER_SCENE.instantiate()
	root.add_child(fighter)
	fighter.position = Vector2(100.0, 160.0)
	fighter.set_control_enabled(true)
	await physics_frame
	await physics_frame

	_send_key(KEY_SPACE, true)
	await physics_frame
	await physics_frame
	_send_key(KEY_SPACE, false)

	_expect(fighter.velocity.y < 0.0, "站在地面时，Space 应赋予向上的跳跃速度")
	_expect(fighter.position.y < 160.0, "跳跃后角色应离开地面")
	_expect(fighter.get_animation_state() == &"jump", "离地后动画状态应为 jump")
	fighter.queue_free()
	floor.queue_free()
	await process_frame


func _jump_lands_once_and_plays_dust() -> void:
	var floor := _create_floor(160.0)
	var fighter := FIGHTER_SCENE.instantiate()
	root.add_child(fighter)
	fighter.position = Vector2(100.0, 160.0)
	fighter.set_control_enabled(true)
	var landing_count := [0]
	fighter.landed.connect(func() -> void: landing_count[0] += 1)
	await physics_frame
	await physics_frame

	_send_key(KEY_SPACE, true)
	await physics_frame
	_send_key(KEY_SPACE, false)
	for _frame in range(120):
		await physics_frame
		if landing_count[0] > 0:
			break

	_expect(landing_count[0] == 1, "一次跳跃落地应只触发一次 landed 信号")
	_expect(fighter.is_on_floor(), "跳跃结束后角色应重新站在地面")
	_expect(fighter.get_animation_state() == &"idle", "落地站姿应立即复用 idle")
	var dust_sprite := fighter.get_node("Visual/LandingDustSprite") as AnimatedSprite2D
	_expect(dust_sprite.visible, "落地后应立即播放独立灰尘动画")
	var landing_dust_x: float = dust_sprite.global_position.x
	var fighter_x_before_move: float = fighter.global_position.x
	_send_key(KEY_D, true)
	for _frame in range(4):
		await physics_frame
	_send_key(KEY_D, false)
	_expect(fighter.global_position.x > fighter_x_before_move, "落地后角色应能立即继续移动")
	_expect(
		is_equal_approx(dust_sprite.global_position.x, landing_dust_x),
		"落地灰尘应固定在落地点，不应跟随角色移动"
	)

	for _frame in range(30):
		await physics_frame
	_expect(not dust_sprite.visible, "四帧灰尘动画结束后应自动隐藏")
	_expect(landing_count[0] == 1, "停留在地面时不应重复触发 landed 信号")

	fighter.queue_free()
	floor.queue_free()
	await process_frame


func _k_toggles_the_persistent_kowtow_action() -> void:
	var floor := _create_floor(160.0)
	var fighter := FIGHTER_SCENE.instantiate()
	root.add_child(fighter)
	fighter.position = Vector2(100.0, 160.0)
	fighter.set_control_enabled(true)
	await physics_frame
	await physics_frame

	_send_key(KEY_K, true)
	await physics_frame
	await physics_frame
	_send_key(KEY_K, false)
	_expect(fighter.get_animation_state() == &"kowtow", "K 键应进入持续磕头动作")

	for _frame in range(45):
		await physics_frame
	_expect(fighter.get_animation_state() == &"kowtow", "松开 K 后磕头动作应持续")

	_send_key(KEY_K, true)
	await physics_frame
	await physics_frame
	_send_key(KEY_K, false)
	await physics_frame
	_expect(fighter.get_animation_state() == &"idle", "再次按 K 应退出持续磕头动作")

	fighter.queue_free()
	floor.queue_free()
	await process_frame


func _l_plays_one_complete_laugh_action() -> void:
	var floor := _create_floor(160.0)
	var fighter := FIGHTER_SCENE.instantiate()
	root.add_child(fighter)
	fighter.position = Vector2(100.0, 160.0)
	fighter.set_control_enabled(true)
	await physics_frame
	await physics_frame

	_send_key(KEY_L, true)
	await physics_frame
	await physics_frame
	_send_key(KEY_L, false)
	_expect(fighter.get_animation_state() == &"laugh", "L 键应进入仰头大笑动作")

	for _frame in range(30):
		await physics_frame
	_expect(fighter.get_animation_state() == &"laugh", "大笑动作应保持足够时间表达完整姿态")

	for _frame in range(50):
		await physics_frame
	_expect(fighter.get_animation_state() == &"idle", "一次性大笑动作结束后应自动回到待机")

	fighter.queue_free()
	floor.queue_free()
	await process_frame


func _autonomous_action_stops_when_control_begins() -> void:
	var floor := _create_floor(160.0)
	var fighter := FIGHTER_SCENE.instantiate()
	fighter.autonomous_delay_min = 0.02
	fighter.autonomous_delay_max = 0.02
	root.add_child(fighter)
	fighter.position = Vector2(100.0, 160.0)
	fighter.set_autonomous_enabled(true)
	for _frame in range(10):
		await physics_frame

	var autonomous_states := [&"look_around", &"doze", &"fan_file"]
	_expect(
		autonomous_states.has(fighter.get_animation_state()),
		"PASSIVE 状态应随机触发一个自主微动作"
	)

	fighter.set_control_enabled(true)
	await physics_frame
	_expect(fighter.get_animation_state() == &"idle", "进入操控应取消自主动作并恢复待机")

	fighter.queue_free()
	floor.queue_free()
	await process_frame


func _fighter_stays_inside_horizontal_bounds() -> void:
	var floor := _create_floor(100.0)
	var fighter := FIGHTER_SCENE.instantiate()
	root.add_child(fighter)
	fighter.position = Vector2(108.0, 100.0)
	fighter.move_speed = 1000.0
	fighter.set_horizontal_bounds(32.0, 110.0)
	fighter.set_control_enabled(true)

	_send_key(KEY_D, true)
	await physics_frame
	await physics_frame
	_send_key(KEY_D, false)

	_expect(fighter.position.x <= 110.0, "角色不应移动到窗口水平边界之外")
	fighter.queue_free()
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
	# Headless macOS buffers synthetic events until a process frame. Flush them
	# so these physics-frame tests behave the same way on every desktop OS.
	Input.flush_buffered_events()


func _expect(condition: bool, message: String) -> void:
	if condition:
		print("PASS: %s" % message)
	else:
		_failures.append(message)
		push_error("FAIL: %s" % message)


func _finish() -> void:
	if _failures.is_empty():
		print("Fighter controller tests passed.")
		quit(0)
	else:
		push_error("Fighter controller tests failed: %d" % _failures.size())
		quit(1)

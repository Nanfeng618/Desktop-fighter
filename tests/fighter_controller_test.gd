extends SceneTree

const FIGHTER_SCENE := preload("res://scenes/fighter.tscn")
const DUMMY_SCENE := preload("res://scenes/training_dummy.tscn")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _controlled_fighter_moves_right()
	await _grounded_fighter_can_jump()
	await _jump_lands_once_and_plays_dust()
	await _fighter_can_jump_over_training_dummy()
	await _k_blinks_in_input_direction_and_finishes()
	await _k_blinks_backward_clamps_to_the_window_and_does_not_stack()
	await _k_blink_passes_through_training_dummy()
	await _l_loops_kneel_frames_without_drift_until_cancelled()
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


func _fighter_can_jump_over_training_dummy() -> void:
	var floor := _create_floor(160.0)
	var fighter := FIGHTER_SCENE.instantiate()
	var dummy := DUMMY_SCENE.instantiate()
	root.add_child(fighter)
	root.add_child(dummy)
	fighter.position = Vector2(165.0, 160.0)
	dummy.position = Vector2(260.0, 160.0)
	fighter.set_control_enabled(true)
	await physics_frame
	await physics_frame

	_send_key(KEY_D, true)
	_send_key(KEY_SPACE, true)
	await physics_frame
	_send_key(KEY_SPACE, false)
	for _frame in range(60):
		await physics_frame
	_send_key(KEY_D, false)

	_expect(
		fighter.position.x > dummy.position.x + fighter.get_gameplay_width() * 0.5 + dummy.get_gameplay_width() * 0.5,
		"角色应能跳过训练假人"
	)

	fighter.queue_free()
	dummy.queue_free()
	floor.queue_free()
	await process_frame


func _k_blinks_in_input_direction_and_finishes() -> void:
	var floor := _create_floor(160.0)
	var fighter := FIGHTER_SCENE.instantiate()
	root.add_child(fighter)
	fighter.position = Vector2(200.0, 160.0)
	fighter.set_horizontal_bounds(0.0, 600.0)
	fighter.set_control_enabled(true)
	await physics_frame
	await physics_frame

	_send_key(KEY_D, true)
	_send_key(KEY_K, true)
	_send_key(KEY_K, false)
	await physics_frame
	_send_key(KEY_D, false)
	_expect(is_equal_approx(fighter.position.x, 320.0), "按住 D 时 K 应向右瞬移 120 单位")
	_expect(fighter.get_animation_state() == &"blink", "K 键应进入一次性瞬移动作")
	var visual := fighter.get_node("Visual")
	_expect(
		visual.get_blink_ghost_count() == 4,
		"瞬移时应沿路径生成四张 idle 残影"
	)

	for _frame in range(20):
		await physics_frame
	_expect(fighter.get_animation_state() == &"idle", "瞬移表现结束后应自动回到待机")
	_expect(visual.get_blink_ghost_count() == 0, "瞬移残影结束后应自动淡出并释放")

	fighter.queue_free()
	floor.queue_free()
	await process_frame


func _k_blinks_backward_clamps_to_the_window_and_does_not_stack() -> void:
	var floor := _create_floor(160.0)
	var fighter := FIGHTER_SCENE.instantiate()
	root.add_child(fighter)
	fighter.position = Vector2(40.0, 160.0)
	fighter.set_horizontal_bounds(32.0, 500.0)
	fighter.set_control_enabled(true)
	await physics_frame
	await physics_frame

	_send_key(KEY_K, true)
	_send_key(KEY_K, false)
	await physics_frame
	_expect(is_equal_approx(fighter.position.x, 32.0), "未按方向键时 K 应向当前朝向反方向瞬移并停在边界")

	var first_blink_x: float = fighter.position.x
	_send_key(KEY_K, true)
	_send_key(KEY_K, false)
	await physics_frame
	_expect(is_equal_approx(fighter.position.x, first_blink_x), "瞬移期间重复按 K 不应叠加位移")

	fighter.queue_free()
	floor.queue_free()
	await process_frame


func _k_blink_passes_through_training_dummy() -> void:
	var floor := _create_floor(160.0)
	var fighter := FIGHTER_SCENE.instantiate()
	var dummy := DUMMY_SCENE.instantiate()
	root.add_child(fighter)
	root.add_child(dummy)
	fighter.position = Vector2(100.0, 160.0)
	dummy.position = Vector2(160.0, 160.0)
	fighter.set_horizontal_bounds(0.0, 500.0)
	fighter.set_control_enabled(true)
	await physics_frame
	await physics_frame

	_send_key(KEY_D, true)
	_send_key(KEY_K, true)
	_send_key(KEY_K, false)
	await physics_frame
	_send_key(KEY_D, false)
	_expect(
		fighter.position.x > dummy.position.x + fighter.get_gameplay_width() * 0.5 + dummy.get_gameplay_width() * 0.5,
		"K 的瞬移路径应能直接穿过训练假人"
	)

	fighter.queue_free()
	dummy.queue_free()
	floor.queue_free()
	await process_frame


func _l_loops_kneel_frames_without_drift_until_cancelled() -> void:
	var floor := _create_floor(160.0)
	var fighter := FIGHTER_SCENE.instantiate()
	root.add_child(fighter)
	fighter.position = Vector2(100.0, 160.0)
	fighter.set_control_enabled(true)
	await physics_frame
	await physics_frame
	var start_position: Vector2 = fighter.position

	_send_key(KEY_L, true)
	await physics_frame
	_send_key(KEY_L, false)
	_expect(fighter.get_animation_state() == &"kneel", "L 键应进入持续下跪动作")
	var visual := fighter.get_node("Visual")
	var kneel_sprite := fighter.get_node("Visual/KneelSprite") as AnimatedSprite2D
	_expect(kneel_sprite.visible, "下跪状态应显示双帧哭泣精灵")
	var sprite_position: Vector2 = kneel_sprite.position
	var kneel_floor_y := kneel_sprite.position.y + (512.0 - 256.0) * kneel_sprite.scale.y
	_expect(is_zero_approx(kneel_floor_y), "下跪 y=512 素材基线必须落在控制器地面 y=0")
	var seen_frames: Dictionary = {}
	for _frame in range(90):
		seen_frames[visual.get_kneel_visual_frame()] = true
		await physics_frame
	_expect(fighter.get_animation_state() == &"kneel", "下跪动作应持续循环而不是自动结束")
	_expect(seen_frames.has(0) and seen_frames.has(1), "L 下跪应循环闭嘴和张嘴两帧")
	_expect(fighter.position.is_equal_approx(start_position), "下跪循环期间角色控制器不得漂移")
	_expect(kneel_sprite.position.is_equal_approx(sprite_position), "下跪循环期间精灵锚点不得漂移")

	var closed_texture := load(
		"res://assets/fighter/businessman/kneel-cry-v1/businessman-kneel-cry-frame-01.png"
	) as Texture2D
	var open_texture := load(
		"res://assets/fighter/businessman/kneel-cry-v1/businessman-kneel-cry-frame-02.png"
	) as Texture2D
	var closed_image := closed_texture.get_image()
	var open_image := open_texture.get_image()
	_expect(closed_image.get_size() == Vector2i(384, 512), "下跪闭嘴帧应为 384x512")
	_expect(open_image.get_size() == Vector2i(384, 512), "下跪张嘴帧应为 384x512")
	var closed_rect := closed_image.get_used_rect()
	var open_rect := open_image.get_used_rect()
	_expect(closed_rect.position.x == open_rect.position.x, "下跪两帧左侧锚点必须一致")
	_expect(closed_rect.size.x == open_rect.size.x, "下跪两帧人物宽度必须一致")
	_expect(closed_rect.end.y == open_rect.end.y, "下跪两帧底部基线必须一致")
	_expect(closed_rect.end.y == 512, "下跪两帧应使用调整后的 y=512 地面基线")

	_send_key(KEY_L, true)
	await physics_frame
	_send_key(KEY_L, false)
	_expect(fighter.get_animation_state() == &"idle", "再次按 L 应结束持续下跪并回到待机")

	_send_key(KEY_L, true)
	await physics_frame
	_send_key(KEY_L, false)
	_send_key(KEY_D, true)
	await physics_frame
	await physics_frame
	_send_key(KEY_D, false)
	_expect(fighter.get_animation_state() == &"run", "移动输入应取消持续下跪动作")
	_expect(fighter.position.x > start_position.x, "取消下跪后角色应立即恢复移动")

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

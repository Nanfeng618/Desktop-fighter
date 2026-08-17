extends SceneTree

const FIGHTER_SCENE := preload("res://scenes/fighter.tscn")

var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(576, 240)
	_validate_dialogue_distribution()
	await _passive_idle_can_show_dialogue()
	await _action_context_replaces_the_current_line()
	await _bubble_stays_inside_the_viewport()
	await _disabling_dialogue_clears_and_blocks_the_bubble()
	_finish()


func _validate_dialogue_distribution() -> void:
	var total_weight := 0.0
	for weight in FighterDialogueLines.IDLE_CATEGORY_WEIGHTS.values():
		total_weight += float(weight)
	_expect(is_equal_approx(total_weight, 100.0), "待机台词分类权重总和应为 100%")
	_expect(
		is_equal_approx(float(FighterDialogueLines.IDLE_CATEGORY_WEIGHTS[&"ai_pua"]), 60.0),
		"无脑推广 AI／职场 PUA 台词占比应为 60%"
	)
	_expect(
		float(FighterDialogueLines.IDLE_CATEGORY_WEIGHTS[&"paper"]) <= 3.0,
		"论文引用台词应保持极低占比"
	)
	_expect(
		FighterDialogueLines.IDLE_POOLS[&"ai_pua"].has(
			"某些同事已经跟不上我们的速度了。"
		),
		"AI PUA 台词池应包含用户确认的代表台词"
	)


func _passive_idle_can_show_dialogue() -> void:
	var floor := _create_floor(220.0)
	var fighter := FIGHTER_SCENE.instantiate()
	root.add_child(fighter)
	fighter.position = Vector2(240.0, 220.0)
	await physics_frame
	await physics_frame

	var dialogue := fighter.get_node("SpeechBubble") as FighterDialogue
	var dialogue_label := dialogue.get_node("Text") as Label
	_expect(FighterDialogue.BUBBLE_CORNER_RADIUS == 12, "气泡圆角应为 12 px")
	_expect(
		FighterDialogue.BUBBLE_BACKGROUND_COLOR == Color.WHITE,
		"气泡背景应为纯白色"
	)
	_expect(
		FighterDialogue.BUBBLE_BORDER_COLOR == Color.BLACK,
		"气泡边框应为纯黑色"
	)
	_expect(dialogue_label.get_theme_font_size("font_size") == 16, "气泡字号应增大到 16 px")
	_expect(fighter.get_animation_state() == &"idle", "非操控角色应保持待机状态")
	_expect(fighter.is_dialogue_enabled(), "非操控状态也必须启用待机台词")
	dialogue.set_random_seed(20260817)
	dialogue.schedule_idle_line_in(0.0)
	await process_frame
	await process_frame
	_expect(dialogue.visible, "非操控待机状态应能显示 PUA 气泡")
	_expect(not dialogue.get_displayed_text().is_empty(), "待机气泡应包含文字")
	_expect(dialogue.get_last_context() == &"idle", "非操控气泡应使用 idle 台词上下文")

	var previous_line := dialogue.get_displayed_text()
	for _index in range(4):
		dialogue.show_context_line(&"idle")
		_expect(dialogue.get_displayed_text() != previous_line, "最近台词不应立即重复")
		previous_line = dialogue.get_displayed_text()

	fighter.queue_free()
	floor.queue_free()
	await process_frame


func _action_context_replaces_the_current_line() -> void:
	var fighter := FIGHTER_SCENE.instantiate()
	root.add_child(fighter)
	fighter.position = Vector2(240.0, 180.0)
	await process_frame

	var dialogue := fighter.get_node("SpeechBubble") as FighterDialogue
	dialogue.show_context_line(&"idle")
	var idle_line := dialogue.get_displayed_text()
	fighter.animation_state_changed.emit(&"blink")
	_expect(dialogue.visible, "动作台词应复用同一个可见气泡")
	_expect(dialogue.get_last_context() == &"blink", "K 瞬移应切换到 blink 台词上下文")
	_expect(dialogue.get_displayed_text() != idle_line, "动作台词应替换正在显示的待机台词")

	fighter.animation_state_changed.emit(&"kneel")
	_expect(dialogue.get_last_context() == &"kneel", "L 下跪应切换到 kneel 台词上下文")
	_expect(dialogue.get_displayed_text() == "爸爸！我错了", "L 下跪气泡应固定为指定台词")
	fighter.animation_state_changed.emit(&"attack")
	_expect(dialogue.get_last_context() == &"attack", "J 三连拳应切换到 attack 台词上下文")

	fighter.queue_free()
	await process_frame


func _bubble_stays_inside_the_viewport() -> void:
	var fighter := FIGHTER_SCENE.instantiate()
	root.add_child(fighter)
	await process_frame
	var dialogue := fighter.get_node("SpeechBubble") as FighterDialogue
	var viewport_size := root.get_viewport().get_visible_rect().size

	fighter.position = Vector2(0.0, viewport_size.y - 4.0)
	dialogue.show_context_line(&"idle")
	await process_frame
	var left_rect := dialogue.get_bubble_global_rect()
	_expect(left_rect.position.x >= 0.0, "角色靠左时气泡不得超出窗口左边缘")
	_expect(left_rect.position.y >= 0.0, "气泡不得超出窗口顶部")

	fighter.position = Vector2(viewport_size.x, viewport_size.y - 4.0)
	await process_frame
	var right_rect := dialogue.get_bubble_global_rect()
	_expect(right_rect.end.x <= viewport_size.x, "角色靠右时气泡不得超出窗口右边缘")
	_expect(right_rect.end.y <= viewport_size.y, "气泡尾部不得超出窗口底部")

	fighter.queue_free()
	await process_frame


func _disabling_dialogue_clears_and_blocks_the_bubble() -> void:
	var fighter := FIGHTER_SCENE.instantiate()
	root.add_child(fighter)
	await process_frame
	var dialogue := fighter.get_node("SpeechBubble") as FighterDialogue

	dialogue.show_context_line(&"idle")
	_expect(dialogue.visible, "停用前气泡应可见")
	fighter.set_dialogue_enabled(false)
	_expect(not dialogue.visible, "窗口隐藏时应立即清除气泡")
	_expect(not fighter.is_dialogue_enabled(), "窗口隐藏时应停用台词系统")
	_expect(not dialogue.show_context_line(&"idle"), "停用后不得继续生成台词")

	fighter.set_dialogue_enabled(true)
	_expect(fighter.is_dialogue_enabled(), "窗口重新显示后应恢复台词系统")
	_expect(dialogue.show_context_line(&"idle"), "恢复后应能重新显示待机台词")

	fighter.queue_free()
	await process_frame


func _expect(condition: bool, message: String) -> void:
	if condition:
		print("PASS: %s" % message)
		return
	_failures.append(message)
	push_error("FAIL: %s" % message)


func _create_floor(top_y: float) -> StaticBody2D:
	var floor := StaticBody2D.new()
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(2000.0, 16.0)
	collision.shape = shape
	collision.position = Vector2(0.0, top_y + 8.0)
	floor.add_child(collision)
	root.add_child(floor)
	return floor


func _finish() -> void:
	if _failures.is_empty():
		print("Fighter dialogue tests passed.")
		quit(0)
		return
	push_error("Fighter dialogue tests failed: %d" % _failures.size())
	quit(1)

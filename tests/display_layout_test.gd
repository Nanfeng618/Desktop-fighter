extends SceneTree

const TEST_CONFIG_PATH := "res://.godot/display-layout-test.cfg"

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_target_visual_heights()
	_test_retina_window_heights()
	_test_small_screen_limits()
	_test_initial_actor_centering()
	_test_invalid_tier_fallback()
	_test_preferences_round_trip()
	_finish()


func _test_initial_actor_centering() -> void:
	_expect(
		is_equal_approx(DisplayLayout.get_centered_actor_x(576.0, 64.0), 288.0),
		"应用启动后人物应位于可活动区域水平正中"
	)
	_expect(
		is_equal_approx(DisplayLayout.get_centered_actor_x(40.0, 64.0), 32.0),
		"极窄窗口中人物初始位置仍不得越过左边界"
	)


func _test_target_visual_heights() -> void:
	for tier in [
		DisplayLayout.SizeTier.STANDARD,
		DisplayLayout.SizeTier.LARGE,
		DisplayLayout.SizeTier.EXTRA_LARGE,
	]:
		var layout := DisplayLayout.calculate_layout(Vector2i(3456, 2234), 2.0, tier)
		var apparent_height := (
			DisplayLayout.BASE_CHARACTER_VISUAL_HEIGHT
			* float(layout["render_scale"])
			/ float(layout["display_scale"])
		)
		var expected_height: float = DisplayLayout.SIZE_TIER_TARGET_HEIGHTS[tier]
		_expect(
			is_equal_approx(apparent_height, expected_height),
			"显示档位 %d 应得到约 %.0f pt 的角色高度" % [tier, expected_height]
		)


func _test_retina_window_heights() -> void:
	var large := DisplayLayout.calculate_layout(
		Vector2i(3456, 2234), 2.0, DisplayLayout.SizeTier.LARGE
	)
	var extra_large := DisplayLayout.calculate_layout(
		Vector2i(3456, 2234), 2.0, DisplayLayout.SizeTier.EXTRA_LARGE
	)
	_expect(large["physical_size"].y == 480, "较大档应保持 240 pt 的 Retina 窗口高度")
	_expect(extra_large["physical_size"].y > 480, "特大档应增加窗口高度以避免动作裁切")
	_expect(extra_large["virtual_size"].y >= 240, "特大档应保留至少 240 逻辑像素高度")


func _test_small_screen_limits() -> void:
	var layout := DisplayLayout.calculate_layout(
		Vector2i(800, 300), 2.0, DisplayLayout.SizeTier.EXTRA_LARGE
	)
	_expect(layout["physical_size"].y == 300, "窗口高度不能超过显示器工作区")
	_expect(layout["virtual_size"].x >= 480, "窄屏应保留最小游戏世界宽度")
	_expect(layout["virtual_size"].y >= 240, "矮屏应保留最小游戏世界高度")


func _test_invalid_tier_fallback() -> void:
	_expect(
		DisplayLayout.normalize_size_tier(999) == DisplayLayout.SizeTier.LARGE,
		"未知显示档位应回退到较大档"
	)
	_expect(
		DisplayLayout.normalize_size_tier("large") == DisplayLayout.SizeTier.LARGE,
		"错误类型的显示档位应回退到较大档"
	)


func _test_preferences_round_trip() -> void:
	var absolute_path := ProjectSettings.globalize_path(TEST_CONFIG_PATH)
	DirAccess.remove_absolute(absolute_path)
	var save_error := DisplayLayout.save_size_tier(
		DisplayLayout.SizeTier.EXTRA_LARGE,
		TEST_CONFIG_PATH
	)
	_expect(save_error == OK, "显示大小偏好应能写入配置")
	_expect(
		DisplayLayout.load_size_tier(TEST_CONFIG_PATH) == DisplayLayout.SizeTier.EXTRA_LARGE,
		"保存的显示大小偏好应能恢复"
	)

	var invalid_config := ConfigFile.new()
	invalid_config.set_value("display", "size_tier", "invalid")
	invalid_config.save(TEST_CONFIG_PATH)
	_expect(
		DisplayLayout.load_size_tier(TEST_CONFIG_PATH) == DisplayLayout.SizeTier.LARGE,
		"损坏的显示大小配置应回退到较大档"
	)
	DirAccess.remove_absolute(absolute_path)


func _expect(condition: bool, message: String) -> void:
	if condition:
		print("PASS: %s" % message)
	else:
		_failures.append(message)
		push_error("FAIL: %s" % message)


func _finish() -> void:
	if _failures.is_empty():
		print("Display layout tests passed.")
		quit(0)
	else:
		push_error("Display layout tests failed: %d" % _failures.size())
		quit(1)

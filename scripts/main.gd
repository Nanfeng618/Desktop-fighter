extends Node2D

const WINDOW_INPUT_REAPPLY_DELAY := 0.15
const MENU_TOGGLE_WINDOW := "toggle_window"
const MENU_TOGGLE_CONTROL := "toggle_control"
const MENU_EXIT_CONTROL := "exit_control"
const MENU_QUIT := "quit"
const DISPLAY_CONFIG_PATH := "user://display.cfg"

enum ControlMode {
	PASSIVE,
	CONTROLLED,
	SUSPENDED,
}

var _tray_indicator_id := -1
var _tray_menu := RID()
var _screen_menu := RID()
var _size_menu := RID()
var _toggle_window_item_index := -1
var _toggle_control_item_index := -1
var _exit_control_item_index := -1
var _window_visible := true
var _target_screen := 0
var _known_screen_count := 0
var _screen_item_indices: Dictionary = {}
var _size_item_indices: Dictionary = {}
var _last_viewport_size := Vector2.ZERO
var _control_mode := ControlMode.PASSIVE
var _gameplay_layout_initialized := false
var _gameplay_ground_y := 0.0
var _size_tier := DisplayLayout.DEFAULT_SIZE_TIER
var _effective_render_scale := 1.0

@onready var _fighter: CharacterBody2D = $Fighter
@onready var _training_dummy: CharacterBody2D = $TrainingDummy
@onready var _ground_collision: CollisionShape2D = $Ground/CollisionShape2D
@onready var _test_background: ColorRect = $TestBackground
@onready var _status_label: Label = $StatusPanel/Label
@onready var _layout_timer: Timer = $LayoutTimer
@onready var _control_hint: ColorRect = $ControlHint
@onready var _control_hint_label: Label = $ControlHint/Label
@onready var _hint_timer: Timer = $HintTimer


func _ready() -> void:
	_size_tier = DisplayLayout.load_size_tier(DISPLAY_CONFIG_PATH)
	_configure_desktop_window()
	_target_screen = DisplayServer.get_primary_screen()
	_apply_window_layout(true)
	_create_system_tray()
	_layout_timer.timeout.connect(_on_layout_timer_timeout)
	_hint_timer.timeout.connect(_on_hint_timer_timeout)
	_apply_control_mode_window_flags()
	_update_control_menu_feedback()
	_fighter.set_autonomous_enabled(true)


func _process(_delta: float) -> void:
	var viewport_size := get_viewport_rect().size
	if viewport_size != _last_viewport_size:
		_last_viewport_size = viewport_size
		_update_gameplay_layout(viewport_size)
		_position_control_hint()


func _exit_tree() -> void:
	_destroy_system_tray()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_hide_window()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if _control_mode == ControlMode.CONTROLLED:
			_suspend_control_mode()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if _control_mode == ControlMode.SUSPENDED:
			_resume_control_mode()


func _input(event: InputEvent) -> void:
	if _control_mode != ControlMode.CONTROLLED:
		return

	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo and key_event.physical_keycode == KEY_ESCAPE:
			_exit_control_mode()
			get_viewport().set_input_as_handled()


func _configure_desktop_window() -> void:
	if not DisplayServer.is_window_transparency_available():
		push_warning("当前系统或渲染器不支持透明窗口。")

	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_RESIZE_DISABLED, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_TRANSPARENT, true)
	var root_window := get_window()
	root_window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root_window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root_window.content_scale_factor = 1.0
	get_viewport().transparent_bg = true


func _apply_window_layout(force: bool = false) -> void:
	var screen_count := DisplayServer.get_screen_count()
	if screen_count <= 0:
		return

	if _target_screen < 0 or _target_screen >= screen_count:
		_target_screen = DisplayServer.get_primary_screen()

	var work_area := DisplayServer.screen_get_usable_rect(_target_screen)
	var display_scale := DisplayServer.screen_get_scale(_target_screen)
	var layout := DisplayLayout.calculate_layout(work_area.size, display_scale, _size_tier)
	var target_size: Vector2i = layout["physical_size"]
	var virtual_size: Vector2i = layout["virtual_size"]
	_effective_render_scale = float(layout["render_scale"])
	get_window().content_scale_size = virtual_size
	var target_position := Vector2i(
		work_area.position.x,
		work_area.end.y - target_size.y
	)

	if force or DisplayServer.window_get_current_screen() != _target_screen:
		DisplayServer.window_set_current_screen(_target_screen)
	if force or DisplayServer.window_get_size() != target_size:
		DisplayServer.window_set_size(target_size)
	if force or DisplayServer.window_get_position() != target_position:
		DisplayServer.window_set_position(target_position)

	_refresh_status_label(display_scale)


func _on_layout_timer_timeout() -> void:
	var screen_count := DisplayServer.get_screen_count()
	if screen_count != _known_screen_count:
		_rebuild_screen_menu()

	if _window_visible:
		_apply_window_layout()


func _create_system_tray() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_STATUS_INDICATOR):
		push_warning("当前平台不支持系统托盘图标。")
		return

	if not NativeMenu.has_feature(NativeMenu.FEATURE_POPUP_MENU):
		push_warning("当前平台不支持原生托盘菜单。")
		return

	_tray_menu = NativeMenu.create_menu()
	_screen_menu = NativeMenu.create_menu()
	_size_menu = NativeMenu.create_menu()
	_toggle_control_item_index = NativeMenu.add_item(
		_tray_menu,
		"进入操控",
		_on_tray_menu_selected,
		Callable(),
		MENU_TOGGLE_CONTROL
	)
	_exit_control_item_index = NativeMenu.add_item(
		_tray_menu,
		"退出操控",
		_on_tray_menu_selected,
		Callable(),
		MENU_EXIT_CONTROL
	)
	NativeMenu.add_separator(_tray_menu)
	_toggle_window_item_index = NativeMenu.add_item(
		_tray_menu,
		"隐藏窗口",
		_on_tray_menu_selected,
		Callable(),
		MENU_TOGGLE_WINDOW
	)
	NativeMenu.add_submenu_item(_tray_menu, "目标显示器", _screen_menu)
	NativeMenu.add_submenu_item(_tray_menu, "显示大小", _size_menu)
	NativeMenu.add_separator(_tray_menu)
	NativeMenu.add_item(_tray_menu, "退出", _on_tray_menu_selected, Callable(), MENU_QUIT)
	_rebuild_screen_menu()
	_rebuild_size_menu()

	var icon := load("res://assets/tray_icon.svg") as Texture2D
	_tray_indicator_id = DisplayServer.create_status_indicator(
		icon,
		"Desktop Fighter",
		_on_tray_icon_activated
	)
	DisplayServer.status_indicator_set_menu(_tray_indicator_id, _tray_menu)


func _destroy_system_tray() -> void:
	if _tray_indicator_id >= 0:
		DisplayServer.delete_status_indicator(_tray_indicator_id)
		_tray_indicator_id = -1

	if _tray_menu.is_valid():
		NativeMenu.free_menu(_tray_menu)
		_tray_menu = RID()

	if _screen_menu.is_valid():
		NativeMenu.free_menu(_screen_menu)
		_screen_menu = RID()

	if _size_menu.is_valid():
		NativeMenu.free_menu(_size_menu)
		_size_menu = RID()


func _rebuild_screen_menu() -> void:
	if not _screen_menu.is_valid():
		return

	NativeMenu.clear(_screen_menu)
	_screen_item_indices.clear()
	_known_screen_count = DisplayServer.get_screen_count()

	for screen_index in range(_known_screen_count):
		var screen_size := DisplayServer.screen_get_size(screen_index)
		var screen_name := "显示器 %d · %d×%d" % [
			screen_index + 1,
			screen_size.x,
			screen_size.y
		]

		var item_index := NativeMenu.add_radio_check_item(
			_screen_menu,
			screen_name,
			_on_screen_selected,
			Callable(),
			screen_index
		)
		_screen_item_indices[screen_index] = item_index

	_update_screen_menu_checks()


func _update_screen_menu_checks() -> void:
	if not _screen_menu.is_valid():
		return

	for screen_index: int in _screen_item_indices:
		NativeMenu.set_item_checked(
			_screen_menu,
			_screen_item_indices[screen_index],
			screen_index == _target_screen
		)


func _rebuild_size_menu() -> void:
	if not _size_menu.is_valid():
		return

	NativeMenu.clear(_size_menu)
	_size_item_indices.clear()
	for tier in [
		DisplayLayout.SizeTier.STANDARD,
		DisplayLayout.SizeTier.LARGE,
		DisplayLayout.SizeTier.EXTRA_LARGE,
	]:
		var item_index := NativeMenu.add_radio_check_item(
			_size_menu,
			DisplayLayout.get_size_tier_label(tier),
			_on_size_tier_selected,
			Callable(),
			tier
		)
		_size_item_indices[tier] = item_index
	_update_size_menu_checks()


func _update_size_menu_checks() -> void:
	if not _size_menu.is_valid():
		return
	for tier: int in _size_item_indices:
		NativeMenu.set_item_checked(
			_size_menu,
			_size_item_indices[tier],
			tier == _size_tier
		)


func _on_size_tier_selected(size_tier: Variant) -> void:
	var requested_tier := DisplayLayout.normalize_size_tier(size_tier)
	if requested_tier == _size_tier:
		return
	_size_tier = requested_tier
	_update_size_menu_checks()
	var save_error := DisplayLayout.save_size_tier(_size_tier, DISPLAY_CONFIG_PATH)
	if save_error != OK:
		push_warning("无法保存显示大小偏好：%s" % error_string(save_error))
	if _window_visible:
		_apply_window_layout(true)
	_update_tray_tooltip()


func _on_screen_selected(screen_index: Variant) -> void:
	var requested_screen := int(screen_index)
	if requested_screen < 0 or requested_screen >= DisplayServer.get_screen_count():
		return

	_target_screen = requested_screen
	_update_screen_menu_checks()
	if not _window_visible:
		_show_window()
	else:
		_apply_window_layout(true)


func _on_tray_icon_activated(mouse_button: int, _position: Vector2i) -> void:
	if mouse_button == MOUSE_BUTTON_LEFT:
		_show_window()


func _on_tray_menu_selected(action: Variant) -> void:
	match String(action):
		MENU_TOGGLE_CONTROL:
			_toggle_control_mode()
		MENU_EXIT_CONTROL:
			_exit_control_mode()
		MENU_TOGGLE_WINDOW:
			_toggle_window()
		MENU_QUIT:
			get_tree().quit()


func _toggle_window() -> void:
	if _window_visible:
		_hide_window()
	else:
		_show_window()


func _toggle_control_mode() -> void:
	match _control_mode:
		ControlMode.PASSIVE:
			_enter_control_mode()
		ControlMode.SUSPENDED:
			_focus_control_window()


func _enter_control_mode() -> void:
	if not _window_visible:
		_show_window()

	_control_mode = ControlMode.CONTROLLED
	_fighter.set_control_enabled(true)
	_apply_control_mode_window_flags()
	call_deferred("_focus_control_window")
	_show_control_hint("操控模式 · A/D 移动 · Space 跳跃 · J 攻击 · K/L 动作 · Esc 退出")
	_update_control_menu_feedback()
	print("Desktop Fighter control mode: controlled")


func _suspend_control_mode() -> void:
	if _control_mode != ControlMode.CONTROLLED:
		return

	_release_control_input()
	_control_mode = ControlMode.SUSPENDED
	_apply_control_mode_window_flags()
	_show_control_hint("操控暂时停止 · 切回窗口后自动恢复")
	_update_control_menu_feedback()
	print("Desktop Fighter control mode: suspended")


func _resume_control_mode() -> void:
	if _control_mode != ControlMode.SUSPENDED:
		return

	_control_mode = ControlMode.CONTROLLED
	_fighter.set_control_enabled(true)
	_apply_control_mode_window_flags()
	_show_control_hint("操控已恢复 · 请重新按键")
	_update_control_menu_feedback()
	print("Desktop Fighter control mode: controlled (resumed)")


func _exit_control_mode() -> void:
	if _control_mode == ControlMode.PASSIVE:
		return

	_release_control_input()
	_control_mode = ControlMode.PASSIVE
	if _window_visible:
		_fighter.set_autonomous_enabled(true)
	_apply_control_mode_window_flags()
	_show_control_hint("已退出操控 · 桌面输入不受影响")
	_update_control_menu_feedback()
	print("Desktop Fighter control mode: passive")


func _release_control_input() -> void:
	_fighter.set_control_enabled(false)


func _update_gameplay_layout(viewport_size: Vector2) -> void:
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return

	_test_background.position = Vector2.ZERO
	_test_background.size = viewport_size

	const GROUND_HEIGHT := 4.0
	var fighter_width: float = _fighter.get_gameplay_width()
	var fighter_half_width := fighter_width * 0.5
	var dummy_half_width: float = _training_dummy.get_gameplay_width() * 0.5
	var ground_shape := _ground_collision.shape as RectangleShape2D
	var new_ground_y := viewport_size.y - GROUND_HEIGHT
	ground_shape.size = Vector2(viewport_size.x, GROUND_HEIGHT)
	_ground_collision.position = Vector2(
		viewport_size.x * 0.5,
		viewport_size.y - GROUND_HEIGHT * 0.5
	)
	_fighter.set_horizontal_bounds(
		fighter_half_width,
		maxf(fighter_half_width, viewport_size.x - fighter_half_width)
	)
	_training_dummy.set_minimum_boundary_bounce_distance(fighter_width)
	_training_dummy.set_horizontal_bounds(
		dummy_half_width,
		maxf(dummy_half_width, viewport_size.x - dummy_half_width)
	)
	if not _gameplay_layout_initialized:
		_fighter.position.y = new_ground_y
		_training_dummy.position = Vector2(
			clampf(
				viewport_size.x * 0.65,
				dummy_half_width,
				maxf(dummy_half_width, viewport_size.x - dummy_half_width)
			),
			new_ground_y
		)
		_gameplay_ground_y = new_ground_y
		_gameplay_layout_initialized = true
	else:
		var ground_shift := new_ground_y - _gameplay_ground_y
		_fighter.position.y += ground_shift
		_training_dummy.position.y += ground_shift
		_gameplay_ground_y = new_ground_y


func _apply_control_mode_window_flags() -> void:
	var is_controlled := _control_mode == ControlMode.CONTROLLED
	var can_receive_focus := _control_mode != ControlMode.PASSIVE
	DisplayServer.window_set_mouse_passthrough(PackedVector2Array())
	DisplayServer.window_set_flag(
		DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH,
		not is_controlled
	)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, not can_receive_focus)
	var native_mode := "passthrough"
	if is_controlled:
		native_mode = "interactive"
	elif _control_mode == ControlMode.SUSPENDED:
		native_mode = "suspended"
	_apply_native_window_input_mode(native_mode)


func _apply_native_window_input_mode(mode: String) -> void:
	if OS.get_name() != "Windows":
		# macOS can use Godot's native WINDOW_FLAG_MOUSE_PASSTHROUGH directly.
		# The helper below only repairs Win32 styles that Windows may overwrite.
		return

	var helper_path := OS.get_executable_path().get_base_dir().path_join("WindowInputHelper.exe")
	if not FileAccess.file_exists(helper_path):
		push_warning("未找到 Windows 鼠标穿透辅助程序：%s" % helper_path)
		return

	var helper_pid := OS.create_process(
		helper_path,
		PackedStringArray([str(OS.get_process_id()), mode]),
		false
	)
	if helper_pid < 0:
		push_error("无法启动 Windows 鼠标模式辅助程序。")


func _focus_control_window() -> void:
	if _control_mode == ControlMode.CONTROLLED:
		DisplayServer.window_move_to_foreground()


func _update_control_menu_feedback() -> void:
	if not _tray_menu.is_valid():
		return

	if _toggle_control_item_index >= 0:
		var control_action_text := "进入操控"
		var control_action_disabled := false
		match _control_mode:
			ControlMode.CONTROLLED:
				control_action_text = "操控中"
				control_action_disabled = true
			ControlMode.SUSPENDED:
				control_action_text = "切回操控"
		NativeMenu.set_item_text(_tray_menu, _toggle_control_item_index, control_action_text)
		NativeMenu.set_item_disabled(
			_tray_menu,
			_toggle_control_item_index,
			control_action_disabled
		)

	if _exit_control_item_index >= 0:
		NativeMenu.set_item_disabled(
			_tray_menu,
			_exit_control_item_index,
			_control_mode == ControlMode.PASSIVE
		)

	_refresh_status_label()
	_update_tray_tooltip()


func _show_control_hint(message: String) -> void:
	_control_hint_label.text = message
	_position_control_hint()
	_control_hint.show()
	_hint_timer.start()


func _position_control_hint() -> void:
	var viewport_size := get_viewport_rect().size
	var hint_width := minf(620.0, maxf(0.0, viewport_size.x - 32.0))
	_control_hint.size = Vector2(hint_width, 56.0)
	_control_hint.position = Vector2(
		maxf(16.0, (viewport_size.x - hint_width) * 0.5),
		16.0
	)


func _on_hint_timer_timeout() -> void:
	_control_hint.hide()


func _refresh_status_label(display_scale: float = -1.0) -> void:
	if display_scale < 0.0:
		display_scale = DisplayServer.screen_get_scale(_target_screen)

	var mode_text := "非操控"
	match _control_mode:
		ControlMode.CONTROLLED:
			mode_text = "操控中"
		ControlMode.SUSPENDED:
			mode_text = "操控暂时停止"

	_status_label.text = "显示器 %d · %s · DPI %.0f%% · 渲染 %.0f%% · %s" % [
		_target_screen + 1,
		DisplayLayout.get_size_tier_label(_size_tier),
		display_scale * 100.0,
		_effective_render_scale * 100.0,
		mode_text
	]


func _show_window() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	_window_visible = true
	_apply_window_layout(true)
	if _control_mode == ControlMode.PASSIVE:
		_fighter.set_autonomous_enabled(true)
	DisplayServer.window_move_to_foreground()
	_apply_control_mode_window_flags()
	get_tree().create_timer(WINDOW_INPUT_REAPPLY_DELAY).timeout.connect(
		_reapply_window_input_mode_after_show
	)
	_update_window_visibility_feedback()
	print("Desktop Fighter window: visible")


func _reapply_window_input_mode_after_show() -> void:
	if _window_visible:
		_apply_control_mode_window_flags()


func _hide_window() -> void:
	# Godot does not allow changing the main Window's visibility. Minimizing is
	# the supported main-window path that reliably removes it from the desktop.
	if _control_mode != ControlMode.PASSIVE:
		_exit_control_mode()
	_fighter.set_autonomous_enabled(false)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
	_window_visible = false
	_update_window_visibility_feedback()
	print("Desktop Fighter window: hidden")


func _update_window_visibility_feedback() -> void:
	if _tray_menu.is_valid() and _toggle_window_item_index >= 0:
		NativeMenu.set_item_text(
			_tray_menu,
			_toggle_window_item_index,
			"隐藏窗口" if _window_visible else "显示窗口"
		)

	if _tray_indicator_id >= 0:
		_update_tray_tooltip()


func _update_tray_tooltip() -> void:
	if _tray_indicator_id < 0:
		return

	var window_text := "窗口已显示" if _window_visible else "窗口已隐藏"
	var control_text := "非操控"
	match _control_mode:
		ControlMode.CONTROLLED:
			control_text = "操控中"
		ControlMode.SUSPENDED:
			control_text = "操控暂时停止"

	DisplayServer.status_indicator_set_tooltip(
		_tray_indicator_id,
		"Desktop Fighter · %s · %s · %s" % [
			window_text,
			control_text,
			DisplayLayout.get_size_tier_label(_size_tier),
		]
	)

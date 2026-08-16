class_name FighterDialogue
extends Node2D

signal dialogue_shown(context: StringName, line: String)

const ANIMATION_IDLE := &"idle"
const ANIMATION_BLINK := &"blink"
const ANIMATION_KNEEL := &"kneel"
const ANIMATION_ATTACK := &"attack"
const ANIMATION_JUMP := &"jump"
const BUBBLE_SIZE := Vector2(216.0, 68.0)
const BUBBLE_RECT := Rect2(-108.0, -34.0, 216.0, 68.0)
const BUBBLE_CORNER_RADIUS := 12
const BUBBLE_BACKGROUND_COLOR := Color.WHITE
const BUBBLE_BORDER_COLOR := Color.BLACK
const TAIL_HEIGHT := 12.0
const VIEWPORT_MARGIN := 6.0
const RECENT_LINE_LIMIT := 5

@export var display_duration := 3.2
@export var fade_duration := 0.2
@export var idle_initial_delay := 4.0
@export var idle_delay_min := 10.0
@export var idle_delay_max := 18.0
@export var kneel_repeat_delay_min := 9.0
@export var kneel_repeat_delay_max := 14.0
@export_range(0.0, 1.0, 0.05) var jump_line_chance := 0.4
@export_range(0.0, 1.0, 0.05) var landed_line_chance := 0.35

var _fighter: CharacterBody2D
var _label: Label
var _random := RandomNumberGenerator.new()
var _dialogue_enabled := true
var _idle_wait_remaining := 0.0
var _kneel_wait_remaining := 0.0
var _bubble_elapsed := 0.0
var _bubble_remaining := 0.0
var _tail_x := 0.0
var _recent_lines: Array[String] = []
var _last_context := StringName()


func _ready() -> void:
	_fighter = get_parent() as CharacterBody2D
	z_index = 100
	_random.randomize()
	_create_label()
	_fighter.animation_state_changed.connect(_on_animation_state_changed)
	_fighter.landed.connect(_on_fighter_landed)
	_schedule_idle_line(true)
	hide()
	queue_redraw()


func _process(delta: float) -> void:
	if visible:
		_advance_visible_bubble(delta)
		_update_bubble_position()

	if not _dialogue_enabled:
		return

	var state: StringName = _fighter.get_animation_state()
	if state == ANIMATION_IDLE:
		_idle_wait_remaining = maxf(0.0, _idle_wait_remaining - delta)
		if is_zero_approx(_idle_wait_remaining):
			show_context_line(&"idle")
			_schedule_idle_line(false)
	elif state == ANIMATION_KNEEL:
		_kneel_wait_remaining = maxf(0.0, _kneel_wait_remaining - delta)
		if is_zero_approx(_kneel_wait_remaining) and not visible:
			show_context_line(&"kneel")
			_schedule_kneel_repeat()


func _draw() -> void:
	var background := BUBBLE_BACKGROUND_COLOR
	var border := BUBBLE_BORDER_COLOR
	var bubble_style := StyleBoxFlat.new()
	bubble_style.bg_color = background
	bubble_style.border_color = border
	bubble_style.set_border_width_all(2)
	bubble_style.set_corner_radius_all(BUBBLE_CORNER_RADIUS)
	draw_style_box(bubble_style, BUBBLE_RECT)

	# Draw the tail over the panel's bottom border. Its fill covers the border
	# between the two base points, while only the two slanted sides are outlined.
	# This leaves no black seam between the tail and the rounded bubble body.
	var tail := PackedVector2Array([
		Vector2(_tail_x - 9.0, BUBBLE_RECT.end.y - 3.0),
		Vector2(_tail_x, BUBBLE_RECT.end.y + TAIL_HEIGHT),
		Vector2(_tail_x + 9.0, BUBBLE_RECT.end.y - 3.0),
	])
	draw_colored_polygon(tail, background)
	draw_polyline(
		PackedVector2Array([tail[0], tail[1], tail[2]]),
		border,
		2.0,
		true
	)


func _create_label() -> void:
	_label = Label.new()
	_label.name = "Text"
	_label.position = BUBBLE_RECT.position + Vector2(12.0, 8.0)
	_label.size = BUBBLE_SIZE - Vector2(24.0, 16.0)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_color_override("font_color", Color(0.07, 0.08, 0.11, 1.0))
	_label.add_theme_color_override("font_outline_color", Color.WHITE)
	_label.add_theme_constant_override("outline_size", 1)
	_label.add_theme_font_size_override("font_size", 16)
	add_child(_label)


func set_dialogue_enabled(enabled: bool) -> void:
	_dialogue_enabled = enabled
	if not enabled:
		_hide_bubble()
		return
	_schedule_idle_line(true)
	if _fighter.get_animation_state() == ANIMATION_KNEEL:
		_schedule_kneel_repeat()


func is_dialogue_enabled() -> bool:
	return _dialogue_enabled


func show_context_line(context: StringName) -> bool:
	if not _dialogue_enabled:
		return false

	var line := _pick_line(context)
	if line.is_empty():
		return false

	_last_context = context
	_label.text = line
	_bubble_elapsed = 0.0
	_bubble_remaining = maxf(display_duration, fade_duration * 2.0)
	modulate.a = 0.0
	show()
	_update_bubble_position()
	_remember_line(line)
	dialogue_shown.emit(context, line)
	return true


func get_displayed_text() -> String:
	return _label.text if _label != null else ""


func get_last_context() -> StringName:
	return _last_context


func get_bubble_global_rect() -> Rect2:
	return Rect2(
		global_position + BUBBLE_RECT.position,
		BUBBLE_RECT.size + Vector2(0.0, TAIL_HEIGHT)
	)


func schedule_idle_line_in(delay: float) -> void:
	_idle_wait_remaining = maxf(0.0, delay)


func set_random_seed(seed: int) -> void:
	_random.seed = seed


func _on_animation_state_changed(state: StringName) -> void:
	if not _dialogue_enabled:
		return

	match state:
		ANIMATION_BLINK:
			show_context_line(&"blink")
		ANIMATION_KNEEL:
			show_context_line(&"kneel")
			_schedule_kneel_repeat()
		ANIMATION_ATTACK:
			show_context_line(&"attack")
		ANIMATION_JUMP:
			if _random.randf() <= jump_line_chance:
				show_context_line(&"jump")
		ANIMATION_IDLE:
			_schedule_idle_line(false)


func _on_fighter_landed() -> void:
	if not _dialogue_enabled or visible:
		return
	if _random.randf() <= landed_line_chance:
		show_context_line(&"landed")


func _pick_line(context: StringName) -> String:
	if context == &"idle":
		var category := _pick_idle_category()
		var pool: Array = FighterDialogueLines.IDLE_POOLS.get(category, [])
		return _pick_recent_safe(pool)

	var action_pool: Array = FighterDialogueLines.ACTION_POOLS.get(context, [])
	return _pick_recent_safe(action_pool)


func _pick_idle_category() -> StringName:
	var roll := _random.randf_range(0.0, 100.0)
	var cumulative := 0.0
	for category in FighterDialogueLines.IDLE_CATEGORY_ORDER:
		cumulative += float(FighterDialogueLines.IDLE_CATEGORY_WEIGHTS[category])
		if roll <= cumulative:
			return category
	return FighterDialogueLines.IDLE_CATEGORY_ORDER.back()


func _pick_recent_safe(untyped_pool: Array) -> String:
	var candidates: Array[String] = []
	for entry in untyped_pool:
		var line := String(entry)
		if not _recent_lines.has(line):
			candidates.append(line)
	if candidates.is_empty():
		for entry in untyped_pool:
			candidates.append(String(entry))
	if candidates.is_empty():
		return ""
	return candidates[_random.randi_range(0, candidates.size() - 1)]


func _remember_line(line: String) -> void:
	_recent_lines.append(line)
	while _recent_lines.size() > RECENT_LINE_LIMIT:
		_recent_lines.pop_front()


func _advance_visible_bubble(delta: float) -> void:
	_bubble_elapsed += delta
	_bubble_remaining = maxf(0.0, _bubble_remaining - delta)
	if is_zero_approx(_bubble_remaining):
		_hide_bubble()
		return

	var fade_in := clampf(_bubble_elapsed / maxf(fade_duration, 0.001), 0.0, 1.0)
	var fade_out := clampf(_bubble_remaining / maxf(fade_duration, 0.001), 0.0, 1.0)
	modulate.a = minf(fade_in, fade_out)


func _hide_bubble() -> void:
	hide()
	_bubble_elapsed = 0.0
	_bubble_remaining = 0.0
	modulate.a = 0.0


func _update_bubble_position() -> void:
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return

	var fighter_position := _fighter.global_position
	var half_width := BUBBLE_SIZE.x * 0.5
	var min_center_x := VIEWPORT_MARGIN + half_width
	var max_center_x := viewport_size.x - VIEWPORT_MARGIN - half_width
	var desired_center_x := fighter_position.x
	var center_x := viewport_size.x * 0.5
	if max_center_x >= min_center_x:
		center_x = clampf(desired_center_x, min_center_x, max_center_x)

	var minimum_center_y := VIEWPORT_MARGIN + BUBBLE_SIZE.y * 0.5
	var maximum_center_y := (
		viewport_size.y - VIEWPORT_MARGIN - BUBBLE_SIZE.y * 0.5 - TAIL_HEIGHT
	)
	# Keep the tail just above the 130 px-tall idle/kneel artwork instead of
	# covering the hair and glasses.
	var desired_center_y := fighter_position.y - 174.0
	var center_y := minimum_center_y
	if maximum_center_y >= minimum_center_y:
		center_y = clampf(desired_center_y, minimum_center_y, maximum_center_y)

	global_position = Vector2(center_x, center_y)
	_tail_x = clampf(fighter_position.x - center_x, -84.0, 84.0)
	queue_redraw()


func _schedule_idle_line(initial: bool) -> void:
	if initial:
		_idle_wait_remaining = maxf(0.0, idle_initial_delay)
		return
	var minimum := minf(idle_delay_min, idle_delay_max)
	var maximum := maxf(idle_delay_min, idle_delay_max)
	_idle_wait_remaining = _random.randf_range(maxf(0.0, minimum), maxf(0.0, maximum))


func _schedule_kneel_repeat() -> void:
	var minimum := minf(kneel_repeat_delay_min, kneel_repeat_delay_max)
	var maximum := maxf(kneel_repeat_delay_min, kneel_repeat_delay_max)
	_kneel_wait_remaining = _random.randf_range(maxf(0.0, minimum), maxf(0.0, maximum))

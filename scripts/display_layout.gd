class_name DisplayLayout
extends RefCounted

enum SizeTier {
	STANDARD,
	LARGE,
	EXTRA_LARGE,
}

const DEFAULT_SIZE_TIER := SizeTier.LARGE
const CONFIG_SECTION := "display"
const CONFIG_SIZE_TIER_KEY := "size_tier"
const BASE_CHARACTER_VISUAL_HEIGHT := 130.0
const BASE_WINDOW_HEIGHT := 240.0
const MIN_VIRTUAL_WIDTH := 480.0
const MIN_VIRTUAL_HEIGHT := 240.0
const SIZE_TIER_TARGET_HEIGHTS := {
	SizeTier.STANDARD: 100.0,
	SizeTier.LARGE: 120.0,
	SizeTier.EXTRA_LARGE: 160.0,
}


static func get_centered_actor_x(viewport_width: float, actor_width: float) -> float:
	var actor_half_width := maxf(0.0, actor_width * 0.5)
	return clampf(
		viewport_width * 0.5,
		actor_half_width,
		maxf(actor_half_width, viewport_width - actor_half_width)
	)


static func normalize_size_tier(value: Variant) -> int:
	if typeof(value) != TYPE_INT:
		return DEFAULT_SIZE_TIER
	var tier := int(value)
	if not SIZE_TIER_TARGET_HEIGHTS.has(tier):
		return DEFAULT_SIZE_TIER
	return tier


static func get_user_scale(size_tier: int) -> float:
	var tier := normalize_size_tier(size_tier)
	return float(SIZE_TIER_TARGET_HEIGHTS[tier]) / BASE_CHARACTER_VISUAL_HEIGHT


static func get_size_tier_label(size_tier: int) -> String:
	match normalize_size_tier(size_tier):
		SizeTier.STANDARD:
			return "标准 · 约 100 pt"
		SizeTier.EXTRA_LARGE:
			return "特大 · 约 160 pt"
		_:
			return "较大 · 约 120 pt"


static func calculate_layout(
	work_area_size: Vector2i,
	display_scale: float,
	size_tier: int
) -> Dictionary:
	var safe_display_scale := maxf(0.1, display_scale)
	var user_scale := get_user_scale(size_tier)
	var requested_render_scale := safe_display_scale * user_scale
	var requested_height := roundi(
		BASE_WINDOW_HEIGHT * safe_display_scale * maxf(1.0, user_scale)
	)
	var physical_size := Vector2i(
		maxi(1, work_area_size.x),
		clampi(requested_height, 1, maxi(1, work_area_size.y))
	)
	var effective_render_scale := minf(
		requested_render_scale,
		minf(
			float(physical_size.x) / MIN_VIRTUAL_WIDTH,
			float(physical_size.y) / MIN_VIRTUAL_HEIGHT
		)
	)
	effective_render_scale = maxf(0.1, effective_render_scale)
	var virtual_size := Vector2i(
		maxi(1, roundi(float(physical_size.x) / effective_render_scale)),
		maxi(1, roundi(float(physical_size.y) / effective_render_scale))
	)
	return {
		"physical_size": physical_size,
		"virtual_size": virtual_size,
		"render_scale": effective_render_scale,
		"display_scale": safe_display_scale,
		"user_scale": user_scale,
	}


static func load_size_tier(config_path: String = "user://display.cfg") -> int:
	var config := ConfigFile.new()
	if config.load(config_path) != OK:
		return DEFAULT_SIZE_TIER
	return normalize_size_tier(
		config.get_value(CONFIG_SECTION, CONFIG_SIZE_TIER_KEY, DEFAULT_SIZE_TIER)
	)


static func save_size_tier(
	size_tier: int,
	config_path: String = "user://display.cfg"
) -> Error:
	var config := ConfigFile.new()
	config.set_value(
		CONFIG_SECTION,
		CONFIG_SIZE_TIER_KEY,
		normalize_size_tier(size_tier)
	)
	return config.save(config_path)

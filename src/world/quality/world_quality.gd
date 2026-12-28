class_name WorldQuality
extends RefCounted
## Applies a quality preset to the renderer and to every world node that cares.
##
## Nodes join [constant GROUP] and implement [code]apply_quality(preset: QualityPreset)[/code];
## they are called once when they ask with [method register] and again whenever the preset changes.

const GROUP := &"quality_aware"
const FOLDER := "res://data/world/quality/%s.tres"
const SETTING := &"video.preset"

static var _current: QualityPreset
static var _hooked := false


static func current() -> QualityPreset:
	if _current == null:
		_current = load(FOLDER % _wanted())
	return _current


## Call from _ready. Applies the current preset to [param node] now and on every change.
static func register(node: Node) -> void:
	node.add_to_group(GROUP)
	_hook(node.get_tree())
	node.call(&"apply_quality", current())


## Switches preset: "low", "medium", "high" or "ultra".
static func use(tree: SceneTree, id: String) -> void:
	use_preset(tree, load(FOLDER % id) as QualityPreset)


static func use_preset(tree: SceneTree, preset: QualityPreset) -> void:
	_current = preset
	apply_to_viewport(tree.root)
	tree.call_group(GROUP, &"apply_quality", _current)


static func apply_to_viewport(viewport: Viewport) -> void:
	var preset := current()
	viewport.positional_shadow_atlas_size = preset.positional_shadow_size
	viewport.mesh_lod_threshold = preset.lod_error
	viewport.msaa_3d = preset.msaa as Viewport.MSAA
	viewport.screen_space_aa = (
		Viewport.SCREEN_SPACE_AA_FXAA if preset.fxaa else Viewport.SCREEN_SPACE_AA_DISABLED
	)
	viewport.anisotropic_filtering_level = preset.anisotropy as Viewport.AnisotropicFiltering
	RenderingServer.directional_shadow_atlas_set_size(preset.directional_shadow_size, true)
	var filter := preset.soft_shadows as RenderingServer.ShadowQuality
	RenderingServer.positional_soft_shadow_filter_set_quality(filter)
	RenderingServer.directional_soft_shadow_filter_set_quality(filter)
	RenderingServer.environment_set_volumetric_fog_volume_size(
		preset.volume_size, preset.volume_depth
	)
	RenderingServer.environment_set_volumetric_fog_filter_active(preset.volume_filter)
	RenderingServer.environment_glow_set_use_bicubic_upscale(preset.msaa > 0)


static func _wanted() -> String:
	var settings := _settings()
	return settings.call(&"get_value", SETTING) if settings else "high"


static func _settings() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null(^"Settings") if tree else null


static func _hook(tree: SceneTree) -> void:
	if _hooked:
		return
	_hooked = true
	apply_to_viewport(tree.root)
	var settings := _settings()
	if settings:
		settings.connect(
			&"changed",
			func(key: StringName, value: Variant) -> void:
				if key == SETTING:
					use(tree, value as String)
		)

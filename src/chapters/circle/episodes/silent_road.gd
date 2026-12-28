extends Episode
## Across the Road Where the Silent Ones Walk. Two of them, coming from both sides, for ever.
##
## Nothing here can be fought. Wait in the moss for the gap and walk; or throw a stone along the
## paving, and go while they consider it; or crawl beneath, where the Road bridges a gully.

const _NEAR := 13.0
const _GONE := 16.0

@export var edge: StoryArea
@export var far_side: StoryArea
@export var walkers: Array[SilentOne] = []

var _was_near := false


func _prepare() -> void:
	edge.reached.connect(_on_edge_reached)
	far_side.reached.connect(_on_far_side_reached)


func _on_edge_reached() -> void:
	chapter.aim_for(&"objective.cross_road")
	await chapter.say_once(&"ch2_190")
	chapter.teach(&"tutorial.silent_one")


func _physics_process(delta: float) -> void:
	super(delta)
	if not is_awake or chapter.has_told(&"road"):
		return
	var distance := INF
	for walker in walkers:
		distance = minf(distance, walker.distance_to(chapter.player.global_position))
	if distance < _NEAR and not _was_near:
		_was_near = true
		chapter.say_once(&"ch2_200")
	elif _was_near and distance > _GONE:
		_pass_by()


func _on_far_side_reached() -> void:
	_pass_by()


func _pass_by() -> void:
	if chapter.has_told(&"road"):
		return
	if _was_near:
		chapter.say_once(&"ch2_210")
	chapter.close_beat(&"road")

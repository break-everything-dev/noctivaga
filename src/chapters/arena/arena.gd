extends Chapter
## A whitebox for trying out movement, light and combat. Not part of the journey; start it with
## [code]--chapter=arena[/code].


func begin(checkpoint: StringName) -> void:
	super(checkpoint)
	($Goal as Interactable).used.connect(_on_goal_used)


func _on_goal_used(_by: Node3D) -> void:
	finish()

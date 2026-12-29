class_name CompanionWarning
extends Resource
## What Naani does when she hears one kind of creature.

## The [member Creature.kind] this is about.
@export var kind: StringName = &""
## Metres at which she hears it.
@export var hears_within := 40.0
## Metres at which she goes down and pulls him with her. 0 for never.
@export var hides_within := 18.0
## Line ids of [code]data/script/barks.json[/code] for one of them, and for several.
@export var one: Array[StringName] = []
@export var several: Array[StringName] = []
## For the second time and later in the same chapter: they refer to the first.
@export var again: Array[StringName] = []
## How many make several.
@export var many := 2

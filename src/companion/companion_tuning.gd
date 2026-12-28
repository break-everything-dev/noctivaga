class_name CompanionTuning
extends Resource
## Every number of Naani's company. How her feet move is in her gait, a [PlayerTuning] of her own.
##
## One rule stands above all of them: she must never be a nuisance.

@export_group("Company")
## Where she likes to walk: metres to his left and behind him.
@export var beside := 1.25
@export var behind := 0.55
## Metres farther behind for each m/s of his speed.
@export var behind_per_speed := 0.22
## Metres from her place at which she starts and stops moving, while he moves and while he stands.
@export var starts_after := 0.9
@export var starts_after_still := 2.6
@export var stops_within := 0.35
## How eagerly she makes up for each metre she is behind, in m/s.
@export var eagerness := 1.5
## Seconds after which she takes his change of direction for a new way and not a glance.
@export var direction_time := 0.45

@export_group("Keeping out of the way")
## Metres she keeps from the line he is walking along.
@export var step_aside := 0.85
## Metres ahead of him in which that matters.
@export var way_ahead := 3.0

@export_group("Catching up")
## Metres behind at which she runs harder than she likes to.
@export var hurry_from := 8.0
@export var hurry_speed := 7.4
## Metres behind at which she may appear nearer to him, if nobody can see it happen.
@export var lost_from := 15.0
## The same after being stuck for this many seconds.
@export var stuck_time := 2.5
@export var stuck_from := 7.0
## Metres behind him where she then comes out of the dark.
@export var return_distance := 6.0

@export_group("Danger")
## Metres behind him, seen from the nearest hunter, where she stays in a fight.
@export var shelter_distance := 2.3
## Metres at which a hunter makes her crouch or move away from it.
@export var too_close := 4.5
## Seconds at most that she holds him down with her.
@export var hold_down_time := 9.0
@export var hold_down_rest := 25.0
## Seconds of pushing the stick after which she understands that he wants to go.
@export var let_up_after := 0.7
## Strength of her hand when she leads him around something, as in [method Player.set_pull].
@export_range(0.0, 1.0) var lead := 0.28

@export_group("Stones")
## Seconds between two stones of hers.
@export var stone_rest := 25.0
@export var throw_windup := 0.32
@export var throw_time := 0.75
@export var stone_speed := 19.0
@export var stone_range := Vector2(2.5, 17.0)
@export var stone_damage := 5.0
@export var stone_stagger := 1.1
## Metres at which the fall of her stone is heard.
@export var stone_clatter := 24.0
## Below this vigour, any blow at him is worth a stone.
@export_range(0.0, 1.0) var saves_below := 0.5
## Metres from him to the searching creature within which she distracts it, and how far away
## from him the stone goes.
@export var distract_within := 17.0
@export var distract_throw := 13.0

@export_group("Being caught")
## Chance that she slips away from a blow meant for her.
@export_range(0.0, 1.0) var slips_away := 0.6
## Seconds he has to free her. Longer with gentler difficulties.
@export var grace := 16.0
## Seconds after that in which nothing can catch her again.
@export var caught_rest := 40.0

@export_group("Strength")
## Strength spent each second at a run, a jog and a walk; and won back standing and sitting.
@export var run_cost := 0.022
@export var jog_cost := 0.0045
@export var walk_cost := 0.0012
@export var stand_rest := 0.012
@export var sit_rest := 0.12
## At this strength she says so, and again after this many seconds.
@export_range(0.0, 1.0) var tired_at := 0.35
@export var tired_reminder := 90.0

@export_group("Life")
## Seconds standing still before she finds something to do, at least and at most.
@export var idle_after := Vector2(3.0, 7.0)
## Seconds between two small sounds or remarks of hers, at least.
@export var hum_every := Vector2(25.0, 60.0)
@export var encourage_every := Vector2(75.0, 150.0)

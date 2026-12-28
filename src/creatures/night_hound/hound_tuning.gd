class_name HoundTuning
extends CreatureTuning
## Every number of the Night-Hounds. Edit data/tuning/creatures/night_hound.tres.

@export_group("Roaming")
## Metres around its home that a pack without a route wanders.
@export var territory := 22.0
@export var trot_speed := 3.0
## Seconds it sniffs in one place, at least and at most.
@export var sniff_time := Vector2(1.8, 4.5)

@export_group("Tracking")
## Seconds it stands and listens when something first catches its ear.
@export var listen_time := 1.1
@export var track_speed := 3.6
## Seconds it noses the ground at each sound it remembers.
@export var nose_time := 1.0
## Metres it casts ahead in the direction the sounds were going, and how often.
@export var cast_distance := 7.0
@export var casts := 3
## Seconds a sound is remembered.
@export var memory := 20.0

@export_group("Hunting")
## Metres from the prey at which the others circle.
@export var ring_radius := 6.6
## How much each hound's distance differs from that.
@export var ring_spread := 1.2
## Degrees per second the ring turns.
@export var ring_turn := 13.0
@export var sidle_speed := 1.5
## Metres at which a howl calls others to the hunt.
@export var howl_reach := 90.0
@export var howl_time := 1.9
## Seconds before the same pack howls again.
@export var howl_rest := 40.0

@export_group("Attack")
## Seconds of crouch and growl before the lunge. Multiplied by the difficulty.
@export var tell_time := 0.6
## The tell is longer by this factor when the player cannot see the hound.
@export var unseen_tell := 1.45
## Degrees per second it can still turn during the tell.
@export var tell_turn := 260.0
## Seconds before the leap from which the aim is fixed. This is what makes a dodge work.
@export var aim_locked := 0.12
## Metres from which it lunges, at least and at most.
@export var lunge_range := Vector2(3.4, 7.2)
@export var lunge_speed := 11.5
## Metres its arc rises over the straight line. The animation lifts the body by itself.
@export var lunge_height := 0.12
## How far in front of its middle the jaws close, plus half a man.
@export var jaw_reach := 2.25
## Metres it leaps beyond the prey.
@export var overshoot := 1.6
## Share of the prey's motion it foresees.
@export_range(0.0, 1.0) var lead := 0.35
@export var bite_damage := 17.0
@export var bite_stagger := 0.35
## Seconds it needs to gather itself after a miss: the player's chance.
@export var recovery := 1.05
## The same after a bite that landed, and after running into something solid.
@export var recovery_after_bite := 0.75
@export var recovery_after_crash := 1.7
## Seconds it may take to get into range before it gives up its turn.
@export var approach_time := 2.6
## Seconds between two attacks of a pack, at least and at most.
@export var attack_gap := Vector2(1.0, 2.3)
## No two blows of anyone land closer together than this.
@export var blow_spacing := 1.0

@export_group("The companion")
## Metres from him at which she counts as strayed, the chance that a turn goes to her then, and
## the seconds before they try it again.
@export var stray_distance := 4.5
@export_range(0.0, 1.0) var stray_chance := 0.5
@export var stray_rest := 35.0

@export_group("Fear")
## Share of its light radius at which hounds first keep away from a fire, and how close they
## dare to circle in the end.
@export var fire_respect := 1.12
@export var fire_daring := 0.62
## Seconds until they dare to attack someone who sits in the light.
@export var boldness_time := 30.0
## Courage lost with each companion that falls, and with a Roar among them. At nothing they run.
@export var grief := 0.36
@export var roar_fear := 0.3
## Courage that comes back each second.
@export var courage := 0.012
@export var flee_time := 9.0

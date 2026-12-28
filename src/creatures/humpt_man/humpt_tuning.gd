class_name HumptTuning
extends CreatureTuning
## Every number of the Humpt Men. Edit data/tuning/creatures/humpt_man.tres.

@export_group("Loitering")
@export var territory := 9.0
@export var linger_time := Vector2(2.0, 6.0)

@export_group("Stalking")
## Speed while creeping up on someone who is not looking.
@export var creep_speed := 1.5
## Metres to which they creep before one of them dares to rush.
@export var closest_creep := 6.5
## Speed at which they lope after someone who gets away, and the distance at which they begin.
@export var follow_speed := 4.6
@export var follow_from := 11.0
## Degrees from the middle of the player's view within which a Humpt Man feels watched, and the
## distance beyond which he does not care.
@export var watched_angle := 34.0
@export var watched_range := 26.0
## The same where it is dark: farther off than this he trusts the night to hide him.
@export var watched_in_dark := 7.5
## Seconds hidden between two peeps, and how long and how far he leans out.
@export var peep_every := Vector2(1.4, 3.4)
@export var peep_time := 1.1
@export var peep_step := 0.95
## Metres at which the band keeps talking to each other.
@export var earshot := 40.0

@export_group("Light")
## Exposure at which he will not go on, and at which it hurts his eyes.
@export_range(0.0, 1.0) var shuns_light := 0.1
@export_range(0.0, 1.0) var dazzled_at := 0.3
@export var flinch_time := 0.9
@export var retreat_speed := 3.0
## Nerve gained each second in the dark, and lost each second while one of them stands in light.
@export var nerve_gain := 0.07
@export var nerve_loss := 0.3
## Nerve gained each second while he runs away from them. Nothing makes them bolder.
@export var nerve_gain_chase := 0.3
## Nerve above which one of them rushes in.
@export_range(0.0, 1.0) var rush_nerve := 0.55

@export_group("Throwing")
@export var throw_tell := 0.85
@export var throw_range := Vector2(5.0, 19.0)
## Metres per second over the ground; slow enough to be seen coming.
@export var stone_speed := 12.0
@export var stone_damage := 11.0
@export var stone_stagger := 0.2
@export var throw_recovery := 0.7
@export var throw_gap := Vector2(3.2, 6.0)
## Share of the prey's motion he foresees.
@export_range(0.0, 1.0) var throw_lead := 0.5
## Metres he misses by, at the far end of his range.
@export var scatter := 0.9

@export_group("Rushing")
@export var rush_range := 10.0
@export var swing_reach := 2.3
@export var swing_tell := 0.7
@export var swing_time := 0.22
@export var swing_damage := 21.0
@export var swing_stagger := 0.5
@export var swing_recovery := 1.1
@export var rush_gap := Vector2(3.0, 6.5)
@export var rush_patience := 3.5
@export var blow_spacing := 1.0
## Tells are longer by this factor when the player cannot see him.
@export var unseen_tell := 1.4

@export_group("The wounded")
## Seconds a fallen one lies still alive, waiting for the others.
@export var bleeds_for := 14.0
@export var drag_speed := 1.25
@export var drag_reach := 20.0
## Metres from the prey at which they are gone.
@export var gone_after := 30.0

@export_group("The gorge")
## Light of the Fountain above which they stand like rocks, and below which they stir.
@export_range(0.0, 1.0) var still_above := 0.35
@export_range(0.0, 1.0) var stir_below := 0.2

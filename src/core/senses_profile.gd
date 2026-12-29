class_name SensesProfile
extends Resource
## How one kind of creature perceives the world. Saved under data/tuning/creatures/.

@export_group("Sight")
## Metres at which a fully lit, standing target can just be made out.
@export var sight_range := 24.0
## Full opening of the sight cone in degrees.
@export_range(10.0, 360.0) var sight_angle := 110.0
## Visibility of a target in complete darkness, as a share of a fully lit one.
@export_range(0.0, 1.0) var sight_in_dark := 0.12
## A target harder to make out than this is not noticed at all, so that crouching in the dark a
## little way off is a way out even from hunters.
@export_range(0.0, 0.5) var faintest := 0.03
## Within this distance a target is felt in any direction and any darkness.
@export var touch_range := 1.8
## Metres at which a brightly lit target is noticed from any direction. 0 turns it off.
@export var light_range := 0.0
## Awareness per second for a target in plain view.
@export var sight_gain := 1.6

@export_group("Hearing")
## Multiplies the radius of every noise. 0 is deaf, 1 a normal ear.
@export var hearing := 1.0
## Awareness from a noise right beside the ear. It falls to nothing at the edge of the noise.
@export var noise_gain := 0.7
## Metres at which the Word is felt in the aether. 0 for creatures that cannot.
@export var word_range := 0.0
## Metres within which whoever runs is noticed at once and for certain, wherever it looks and
## however dark it is. 0 for creatures that need their eyes and ears for it.
@export var running_range := 0.0
## Once it hunts, anything faster than this (m/s) counts as running. Slower than a jog.
@export var hunted_pace := 2.9
## Multiplies sight and hearing gains while the target runs.
@export var running_factor := 1.0

@export_group("Mind")
@export_range(0.0, 1.0) var uneasy_at := 0.2
@export_range(0.0, 1.0) var seeking_at := 0.5
## Awareness lost per second when nothing is perceived.
@export var forgetting := 0.12
## Seconds without a sign of the target before a hunter gives up (GDD: about 8).
@export var lose_after := 8.0
## Seconds spent returning, in which it is noticed again more easily.
@export var return_time := 10.0

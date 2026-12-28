class_name DiskosTuning
extends Resource
## Every number of the Diskos (GDD, section 2.2). Edit data/tuning/player/diskos.tres.

@export_group("Charge")
@export var full_charge := 100.0
@export var spin_drain := 6.0
@export var strike_cost := 4.0
@export var roar_cost := 35.0
@export var recovery := 5.0
## Seconds after the last use before charge comes back.
@export var recovery_delay := 1.0
## Damage of the plain blade, when no charge is left.
@export_range(0.0, 1.0) var empty_damage := 0.5

@export_group("Spinning")
@export var spin_up_time := 0.4
@export var spin_light_radius := 14.0
@export var spin_noise := 28.0
## Damage gained while the disc spins.
@export var spin_damage := 1.25
## Seconds between two reports of its hum to the ears of the Land.
@export var hum_interval := 0.5

@export_group("Strikes")
@export var chain: Array[BlowTuning] = []
@export var one_handed: BlowTuning
@export var strike_noise := 16.0
@export var flash_radius := 7.0
@export var flash_time := 0.22
## Metres and degrees within which a blow turns towards a foe by itself.
@export var aim_range := 3.4
@export var aim_angle := 75.0
## The step into a blow stops at this distance from the foe.
@export var arm_length := 1.5

@export_group("Roar")
@export var roar_gather := 0.5
@export var roar_recovery := 0.7
@export var roar_reach := 9.0
@export var roar_damage := 22.0
@export var roar_stagger := 1.8
@export var roar_noise := 45.0
@export var roar_light_radius := 26.0
@export var roar_flash_time := 0.9

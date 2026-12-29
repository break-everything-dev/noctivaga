class_name WatcherTuning
extends Resource
## How the Watcher of the North-East listens. Edit data/tuning/creatures/watcher.tres.

@export_group("Hearing")
## Metres at which a noise is heard at half its strength. It falls off gently: the ear is vast.
@export var half_distance := 90.0
## Radius of a noise in metres that counts as one, and how steeply louder ones count for more.
@export var reference_noise := 13.0
@export var loudness_power := 1.7
## Stir for one noise of reference loudness right below the ear.
@export var gain := 0.022
## A step this loud (metres) turns the ear at once and stirs it to at least this much: nobody runs
## past it unheard. Scaled by the difficulty.
@export var startling_noise := 17.0
@export_range(0.0, 1.0) var startled_to := 0.45
## A thrown stone lands somewhere else: this share of its noise counts.
@export_range(0.0, 1.0) var stone_share := 0.5

@export_group("Losing interest")
## Seconds of quiet before it begins to forget, and how much it forgets each second then.
@export var patience := 2.2
@export var forgetting := 0.022
## Stir it falls back to after it woke and the Land has settled.
@export_range(0.0, 1.0) var after_waking := 0.35

@export_group("Thresholds")
@export_range(0.0, 1.0) var uneasy_at := 0.3
@export_range(0.0, 1.0) var quiver_at := 0.6
## How far below a threshold the stir must fall before it can be crossed again.
@export_range(0.0, 0.3) var slack := 0.08

@export_group("The ear")
## Seconds the ear takes to follow the stir, and to turn towards a noise.
@export var follow_time := 0.8
@export var turn_time := 3.5

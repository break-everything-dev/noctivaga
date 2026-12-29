extends Node
## The message board of the game: signals only, no state and no logic.
##
## Anything that crosses a folder boundary (player to HUD, creature to music, world to
## captions) goes through here, so that no part has to know who is listening.

# --- The senses of the Land ---

## Something was heard. [param radius] is how far a normal ear can hear it, in metres.
signal noise_made(at: Vector3, radius: float, source: Node)
## Someone sent the Word through the aether. [param true_word] is false for a failed attempt.
signal word_sent(at: Vector3, true_word: bool, source: Node)
## A call travels through the aether: [code]&"true"[/code], [code]&"mute"[/code],
## [code]&"hollow"[/code] or [code]&"stumbling"[/code].
signal aether_call(at: Vector3, kind: StringName, source: Node)
## One beat of a call or of the Word. [param weight] is 1 for a heavy beat, less for a light one.
signal aether_beat(at: Vector3, weight: float, source: Node)

# --- Tapping the Word ---

signal word_entry_started(rhythm: WordRhythm)
## [param index] is the beat that was tapped, [param offset] how late (+) or early (-) it was.
signal word_entry_tapped(index: int, offset: float, accepted: bool)
signal word_entry_finished(success: bool)
## He was only offered to beat it, and let it be.
signal word_entry_left
## How much of the figure is shown to whoever beats it next: 3 marks and words, 2 marks, 1 only the
## rings of his own beats, 0 only the key, and that only if he hesitates, -1 nothing whatever.
signal word_help_changed(level: int)

# --- The Wanderer ---

signal player_ready(player: Node3D)
signal player_hurt(amount: float, source: Node)
signal player_destroyed(cause: StringName)
## Vigour from 0 to 1. The seams of the armour show it.
signal vigour_changed(ratio: float)
signal diskos_changed(charge: float, spinning: bool)
## Breath from 0 to 1. Only the optional classic display shows it.
signal stamina_changed(ratio: float)
signal listening_changed(active: bool)
signal dread_changed(amount: float)
## The interactable in reach, or null when there is none.
signal interactable_focused(target: Interactable)
## The player asked for the way. [param direction] is flat and normalised.
signal guide_pulsed(at: Vector3, direction: Vector3)
signal stone_landed(at: Vector3, radius: float)
## A stone fell where there is nothing to land on.
signal stone_lost(at: Vector3)
## Asks the camera to shake; [param trauma] runs from 0 to 1 and fades with distance from
## [param at]. The comfort settings are applied by the camera, never by the sender.
signal camera_shaken(trauma: float, at: Vector3)

# --- Creatures ---

signal awareness_changed(creature: Node3D, state: Senses.Awareness)
## Every attack must announce itself with this before it can land (GDD, fairness rules).
signal attack_telegraphed(creature: Node3D, seconds: float)

# --- Chapters and story ---

signal checkpoint_reached(id: StringName)
signal objective_changed(text_id: StringName)
## Teach something now: the text id of a hint. Lines with a [code]prompt[/code] do this by
## themselves.
signal hint_requested(text_id: StringName)
## Show the name of the game over the picture, as at the end of the prologue.
signal wordmark_requested(seconds: float)
## The stage is dark and a chapter is about to be loaded. An empty checkpoint means its beginning.
signal chapter_loading(id: StringName, checkpoint: StringName)
signal chapter_started(id: StringName)
signal chapter_finished(id: StringName)
signal landmark_seen(id: StringName)
signal record_unlocked(id: StringName)
## A moment of the story begins or is over: the [code]beat[/code] of its lines in data/script.
signal beat_started(chapter: StringName, beat: StringName)
signal beat_finished(chapter: StringName, beat: StringName)
## The player picked up or looked closely at something that a Record may belong to.
signal thing_found(id: StringName)
signal speech_started(line: Dictionary)
signal speech_finished(id: StringName)
## A sound worth reading. [param at] is a [Vector3], or null when it has no place.
signal captioned(text: String, at: Variant)
## How long the skip button has been held, from 0 to 1.
signal skip_progressed(ratio: float)
signal cutscene_changed(active: bool)

# --- Application ---

signal pause_changed(paused: bool)
## Something went wrong that the player should know of, as a text id such as
## [code]&"system.save_failed"[/code].
signal trouble_met(text_id: StringName)
## No chapter is on stage: the title screen may show itself.
signal title_entered
signal input_device_changed(is_pad: bool)

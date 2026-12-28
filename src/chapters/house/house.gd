class_name HouseChapter
extends StoryChapter
## Chapter 3, the House of Silence: three calls in the night, a hill where sound ends, and one
## young man who can still be reached.

## Kept for chapter 7, see docs/STORY.md, section 4.
const SAVED := &"youth_saved"
const LOST := &"youth_lost"


func begin(checkpoint: StringName) -> void:
	super(checkpoint)
	Audio.ambience(&"house_country")
	if checkpoint != &"hill":
		play(&"circle")
	player.murmurs.idle_set = &"idle_house"


## What became of Corin, for this chapter and for the journey.
func decide_youth(is_saved: bool) -> void:
	set_flag(SAVED, is_saved)
	set_flag(LOST, not is_saved)
	SaveGame.remember(SAVED, is_saved)
	SaveGame.remember(LOST, not is_saved)

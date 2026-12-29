# Story

For whoever voices, stages, scores or rewrites this. The words themselves are in `data/script/`, and the Records in `data/codex/records.json`. Spoilers from the first line on.

## 1. The story on one page

A man remembers a summer evening. A woman stands at a gate that sticks, humming a tune she never finishes. She asks whether he would know her in the dark. He laughs, and she tells him to answer properly, and the sun goes out before he can. *She died first. Then I did. The sun took longer.*

He is born again at the other end of time, in the Last Redoubt, a lit pyramid eight miles high that holds everyone there is. He is a scholar, teased for believing in the sun. He has the Night-Hearing, and one night he hears a voice from the far side of the dark: Naani, who has said good night to nobody for six years because her dying city sleeps better for it. *Good night, whoever you aren't. We are still here.* He answers with the Master-Word, the one rhythm that the powers of the dark cannot copy. For some nights they talk. She hums half a tune, and it is the same half. Then her voice is cut off in the middle of its last word.

He goes to fetch her. He passes under the Watcher that listens. He passes the House of Silence, which speaks in her voice, kindly, and has everything of hers except her jokes. He goes down the Mighty Slope with no light at all, throwing stones and listening to where they land, while something walks beside him on the left. In a black pyramid he finds a children's drawing of the sun, and then her, with a stone in her hand. She makes him say the Word properly. She remembers a gate.

They walk home together. She hears farther than he does and is funnier than he is. It was she who walked on his left: she used to shut her eyes and pretend. Under the House, almost past it, she begins to tell him the first thing she will do when they are home, and stops in the middle of the sentence.

He carries her. The whole Land wakes. The Redoubt sees them, and its millions begin to say her own good night back to her, and then to beat the Word for him to walk in. To save them it puts out every light it has, even the one in the Tower that is always lit. In that dark he answers the question from the gate. He brings her in. She has no heartbeat.

They lay her on the Last Road, with the stone still in her hand, because nobody could open it. The Road carries her into the light at the foot of the Dome. He says the Word once more, out of manners. And from inside the light a stone knocks on metal: heavy, wait, heavy, light, heavy. Control comes back to the player for one thing. *Run.*

In the Underground Fields, in made light, there is a gate that sticks, built wrong on purpose from his description. She has her back to him. *You're late.* In the first scene he walked. *I ran*, he says. She turns round, and the tune goes on past the place where it stops.

## 2. People, and how to cast them

Light British accents throughout, none of them regional enough to place. Never imitate a real person. Everybody underplays: if a line can be thrown away, throw it away.

| | Age | Timbre | Pace | Notes |
|---|---|---|---|---|
| **The Wanderer** (`wanderer`) | 25 as he lives it. The narration is the same man a few years on | Light baritone, dry, warm underneath, close to the microphone | Unhurried. Leaves air | A scholar, not a soldier. Tender, stubborn, accurate. Narration is written almost without contractions; when he speaks aloud he uses them. He is never grand about himself. When it matters most he becomes plainer, not louder. We never learn his name, and he tells us why |
| **Naani** (`naani`) | 24 | Clear mezzo, a grain of tiredness, quick to laugh | Faster than he is, with sudden stops | Practical courage. Jokes are how she keeps other people going, and herself. Chapter 1 is mind-speech: thin, intimate, no room. From chapter 5 we hear her in air for the first time, hoarser and more real |
| **Mirdath** (`mirdath`) | 24 | Naani's voice, rested, lighter, closer | Easy | Five short lines in sunlight. She has all the time in the world |
| **The Master Monstruwacan** (`monstruwacan`) | About 80 | Dry tenor gone papery, exact consonants | Measured. Full stops are full | Hides love in data. The more he feels, the more precise he becomes. No contractions, ever, except when his voice breaks its own rules in the last chapters |
| **The False Voice** (`false_voice`) | None | Naani's voice with everything true taken out: no tiredness, no breath, no hesitation, no jokes | Perfectly even | Never sinister, never cross, never whispering for effect. It is kind, close and a little too complete. It should be the best-recorded voice in the game. Do not process it to sound evil |
| **The Gate-Warden** (`gate_warden`) | 55 | Bass, gravel, gentle | Few words, well apart | Has said *mind the step* to people who did not come back |
| **The Youth** (`youth`) | 20 | Light tenor | Dreamy in the trance, then all breath | His name is Corin. The House takes it from him, and he gives it back to us in chapter 7. The murmurs on the hill can be the same voice at small pitch shifts |
| **The Millions** (`millions`) | All | A crowd built up in layers, from a dozen to more than can be counted | Together, but never machine-perfect | They speak as people do to a child at bedtime. Only *Run!* is a shout |

Spoken by voice machines, so: lines cut off by a sound or a person carry the whole sentence in `say`, and the `feel` note says where to cut. Cut hard, with no fall in pitch. `pronunciation.json` in `tools/story/` lists the invented names.

## 3. Things that come back

The story is held together by small objects. If a scene has to lose something, do not lose these.

| Thing | Planted | Returns | Pays off |
|---|---|---|---|
| **The sun** on the back of the neck | Prologue | Ch 1, he tells her children. Ch 5, their drawing of it, with a face. Ch 6, *By everything else* | Epilogue, *It is warm on the back of the neck* |
| **The tune** (main theme) stops at the same note every time | Prologue | Ch 1 and 5 to 6, Naani has the same half. **Ch 3, the House finishes it**, sweetly and wrongly, and that is how he knows | Last shot: she hums on past the stop. The true ending must differ from the false one: it should be plainer, and rise |
| **The gate** that sticks | Prologue, *It sticks. Lift it, then push* | Ch 5, *There was a gate* | Epilogue. The Master had it hung badly on purpose. Nobody tells the player how to open it |
| **"Say it properly"** | Mirdath, prologue | The Master, ch 1. Naani, ch 5 | Ch 7, he answers her question. Epilogue, *You said it properly* |
| **"Would you know me in the dark?"** | Prologue, unanswered | Ch 6, *I am saving it for when we are home* | Ch 7, with every light in the world out |
| **"Still here"** | Ch 1, her nightly sign-off | Ch 1, cut off after *still*. Ch 5, he says it for her. Ch 7, the Millions say it to her | Epilogue, her first words. Keep the phrase out of everything else |
| **Her stone** | Ch 5, in her hand; she knocks the Word with it | Ch 6, she goes back for it, and is still holding it when she falls | Epilogue, it knocks the Word. Same sound as in ch 5, very far away |
| **On the left** | Ch 4, something walks beside him | Ch 6, it was her. Ch 7, *It's my turn* | Epilogue, *I walked on the left* |
| **He walked** | Prologue: he could have run (sprint is locked) | Ch 7: he cannot run | Epilogue: *Run*, then *I ran* |
| **The light in the Tower** | Prologue, *somebody had left a light on* | Ch 1, 4 | Ch 7, it goes out for her |
| **Mind the step** | Ch 1, the Gate | | Ch 7, the Circle |
| **The Laughter** | Ch 1, *We have never learned what is funny* | | Ch 7, *It was us* |
| **The ear** | Ch 1, nobody living has seen it move | Ch 2 | Ch 7 |
| **Yellow stitches** | Ch 1, the strap of his pack | | Epilogue, her robe |
| **Horses, little fingers, supper, a bath** | Ch 2 | Ch 6 | Epilogue. These are the jokes. They earn the rest |

## 4. Conditions

A line with `when` is spoken only if the chapter says so.

| `when` | True if |
|---|---|
| `word_failed` | The player has just missed the rhythm of the Word |
| `ear_half` | The North-Eastern Watcher's ear has passed half quiver for the first time |
| `caught_by_ear`, `not_caught_by_ear` | It did, or did not, reach full quiver in chapter 2. Kept for chapter 7 |
| `followed_first_call`, `refused_first_call` | The player went well uphill toward the first false call, or turned from it or tested it |
| `youth_saved`, `youth_lost` | Corin was woken in chapter 3, or not. Kept for chapter 7 |

If a save carries no answer, use `not_caught_by_ear` and `youth_saved`.

## 5. Notes for staging

- **Sparse narration.** The Wanderer never describes what is on screen. If a line would explain a picture that already works, cut the line.
- **Chapter 1**: the `glass_*` beats wait for the player's eye and may come in any order. The chapter moves on after the first four. `night_*` beats are separated by the lamps dimming, and each opens with the player sending the Word.
- **Chapter 3**: after `ch3_200` the Wanderer's lines are `silent`: subtitles with no sound. Force them on even if the player has subtitles off. The False Voice is then the only thing that can be heard.
- **Chapter 4**: nothing on screen, in the aether or in the captions may confirm the thing on his left.
- **Chapter 5**: `ch5_080` needs a slate that can be read. `ch5_050` needs a child's drawing: a yellow circle, rays, a face. Before `ch5_200` she knocks the Word on rock with her stone.
- **Chapter 6**: at `ch6_450` every sound stops with her, music too. Do not bring the music back until chapter 7.
- **Chapter 7**: nothing may be heard under `ch7_260`.
- **Epilogue**: the knock comes after a full, uncomfortable silence, at least one length of the Word. It must also be readable by eye: four rings from the light. No speech between *I ran* and the credits.

- **Records** unlock by `look` (rest the eye on a landmark), `survive`, `reach` (a beat) or `find`. The `target` is a beat id, except for two things that must be placed: `stone_of_cities`, a carved slab off the path in chapter 6 (houses on a long road, a low sun ahead of them), and `statue`, a man in broken armour carrying a woman, at the edge of the Fields in the epilogue. `slate` is her slate in chapter 5.

### Barks

`Speech.bark()` picks one line of a set at random, except for sets named `talk_*`: those are short exchanges, played once, in order.

| Sets | When |
|---|---|
| `idle_*` | Walking undisturbed, 60 s or more since the last line. `idle_homeward` once she is with him |
| `after_fight`, `hurt`, `hurt_badly`, `light_spent`, `spotted`, `lost_them`, `silent_near` | As named. Not more than one in 15 s |
| `last_fire` | One line, at the fire beyond the House |
| `rest_alone`, `rest_together`, `talk_*` | Seated at a fire-hole, after the story lines of that fire |
| `throw_lands`, `throw_lost` | One throw in four, once the first stones have been explained |
| `astray`, `astray_together`, `compass` | No progress for two minutes; the guide pulse |
| `word_fail_master` (ch 1), `word_fail_alone`, `word_answered` | After an attempt at the Word. In chapter 5 use `ch5_190` |
| `watch_from_tower` | Chapter 2 only, far from danger |
| `youths_murmur`, `false_voice_calls` | Chapter 3. The False Voice also in chapter 6, under the House |
| `naani_hears_*` then `naani_left`, `_right`, `_ahead`, `_behind` | One of each, joined without a gap, before the player can see the creature |
| `naani_urgent`, `naani_all_clear`, `naani_encourages`, `naani_hand_taken`, `naani_hand_dropped`, `naani_fights`, `naani_sees_him_hurt`, `naani_asks_to_wait`, `naani_tired` | Chapter 6. All spoken by her own mind (`src/companion`), like the row above; chapters need not ask for them |
| `carry_talk`, `millions_keep_time` | Chapter 7, before and after the lights go out. Never between `ch7_250` and `ch7_330` |
| `destroyed`, `destroyed_together`, `destroyed_carrying` | On the black before a retry. The teller has told it wrong |

## 6. What we changed from the book, and why

- **Who Naani is.** In the novel she is brave and mostly obedient, and he corrects her, more than once with a blow. Ours is his equal and often ahead of him. Her courage, her Night-Hearing, her cunning with food and cloak, and the way she poled a raft to save him while he lay senseless are all Hodgson's.
- **Left out**: the lessoning, the play-quarrels, the bathing, the capsule and knife material that the GDD rules out, the fate of the wounded youths, the floggings, the talk of master and slave.
- **The youths** went before the Wanderer in the book as well, and were lost in the House to the last man. We leave them walking so that one can be reached.
- **The Word** has no stated rhythm in the novel. That it is a beat, that it is solemn, and that evil things cannot make it, are his. The light beat is ours.
- **The thing that walks beside him** on the Slope is in the book, harmless and unexplained. We explain it.
- **The tune.** In the book it is a poem that he wrote for Mirdath, which Naani speaks in her sleep, and an old song she half remembers. A game can hum.
- **The stone.** He throws one on a strap to feel his way down the Slope; she learns to tell the hours by the sound of it. We put it in her hand.
- **Her waking.** In the novel the vapour of the Earth-Current stirs her on the Last Road, and the Millions see it before he dares to. Ours is heard, because this is a game about listening.
- **Geography.** The Country of Seas, the upward gorge, the slugs, the island and the raft are gone; the way out and the way back each lost some weeks. The Lesser Redoubt stands beyond the first gorge.
- **The second meeting at a gate** is ours. The gap in the hedge, that was her own secret way, is his.
- **The language.** Hodgson wrote a kind of seventeenth century that never existed. We kept its gravity and its odd angles, and left the fog. His own sentences are in the Records and at the head of each chapter.

## 7. Working on the script

`python3 tools/story/validate_script.py --stats` checks every file and prints speaking times. With `--novel FILE` it compares each quotation with a plain text of the book, word for word. Ids run in tens so that lines can be added between them. Do not reuse the id of a removed line: its voice file may still exist.

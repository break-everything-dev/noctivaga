# Noctivaga: game design document

*A journey across the Night Land.* Adapted from **The Night Land** by William Hope Hodgson (1912, public domain).

The title is Latin for "night-wandering". Lucretius calls the stars *noctivagae faces caeli*, "the night-wandering torches of heaven". In this game you are one lit thing, walking through the dark.

## 1. The promise

> The sun is dead. Millions of people live in one lit pyramid. You have heard a woman's voice from the far side of the dark, and you are going to walk there and bring her home.

Third person, single player, about 60 to 75 minutes, no filler. Linux and Windows. Keyboard and mouse or gamepad. Entirely offline.

### Pillars. Every feature must serve at least one; cut it if it serves none.

1. **Light is a voice.** Your light shows you the world and shows the world you. Every light in the landscape is a place, a danger, or a promise.
2. **Listen before you walk.** Hearing is as important as sight. The central mechanic, the Master-Word, is a rhythm you learn by ear (and by eye).
3. **Small under vast things.** The Watchers are mountains that look at you. Scale, distance and slowness are the spectacle.
4. **You go out alone and come home with someone.** The first half teaches solitude, so that the second half can take it away.

### Tone
Awe first, dread second, tenderness always underneath. Never gore, never jump scares for their own sake, never jokes at the book's expense. The romance is between two adults (the Wanderer is 25, Naani is 24), and it is gentle and equal: she hears farther than he does, and she saves him at least once. We leave out the parts of the novel that have aged badly (the "lessoning" of Naani, the chapters of play-quarrels) and the capsule/knife material. Never include or allude to self-harm.

## 2. The three verbs

### 2.1 Walk
Weighty, readable, responsive. Walk 2.2 m/s, jog 4.2, sprint 6.0 (stamina), crouch 1.4. Acceleration about 0.15 s to full speed. Dodge-roll covers 3.6 m in 0.55 s with 0.25 s of safety. The character leans, breathes, looks at points of interest, and stumbles on slopes over 40 degrees. The camera is a shoulder-height orbit at 3.4 m that breathes out to 5 m when sprinting, slides in when listening, and frames landmarks when the player holds *Look*.

### 2.2 The Diskos
A grey-metal staff with a disc blade at its head that spins, roars and shines. It is weapon, lantern and beacon at once.

| State | Light | Noise | Use |
|---|---|---|---|
| At rest | none (faint ember line) | none | Stealth |
| **Spinning** (hold/toggle) | bright blue-white, 14 m | loud, 28 m | See, frighten small things, open sealed doors, burn off the House's pull |
| **Strike** (tap; three-hit chain) | flashes | 16 m | Fight |
| **Roar** (hold strike; costs 35 charge) | blinding pulse | 45 m | Break a pack, stagger a giant |

Charge 0 to 100. Spinning drains 6/s, strikes cost 4 each. It regains 5/s at rest, and all of it at a fire-hole. At zero it still works as a plain blade at half damage, so the player is never helpless. The disc's segments show charge, so there is no need for a bar.

### 2.3 Night-Hearing
Hold *Listen* and the world hushes. Movement drops to a creep, the camera closes in, colours drain, and the **aether** layer rises: a low shimmer in which living things are soft pulses and calls are rings travelling outwards from where they were made.

While listening, tap *Call* to **send the Master-Word**. Its rhythm is:

```
DOOM . . DOOM da DOOM . . . .        beats at 0.00, 0.90, 1.35, 1.80 s; the third is light; the figure lasts 3.6 s
```

A true voice answers in that rhythm. A false voice cannot make the Word. In the book the evil powers "have no power to say the Master-Word", so false calls either carry no beat or a wrong one:

- **Mute**: her voice, sweet words, no beat at all.
- **Hollow**: `DOOM . . DOOM . . DOOM` (the light beat is missing).
- **Stumbling**: `DOOM . . DOOM da da DOOM` (one light beat too many).

This is the game's one puzzle language. We teach it in safety (chapter 1), use it as a compass (chapter 2), attack the player with it (chapter 3), rely on it blind (chapter 4), let it reunite two people (chapter 5), and let ten million people beat it for you (chapter 7). **It must always be legible without sound**: each beat is drawn as a ring (heavy = thick, light = thin), and in the listening HUD as a row of marks.

Sending the Word is not free. It stirs the aether and Silent Ones within 40 m turn towards it.

## 3. What lives in the dark

| Creature | Role | How it senses | How to deal with it |
|---|---|---|---|
| **Night-Hound** | Fast pack hunter, size of a small horse | Hearing first (footsteps, Diskos), then sight | Stay quiet, use fire-holes (they circle but do not enter the light for a while), or fight: they lunge after a clear 0.6 s crouch-and-growl tell. 3 hits. A howl calls others |
| **Humpt Man** | Stooped, strong, half-human. Curious and cruel | Sight at short range; hates bright light | Hunts in threes from the dark between lights. Backs away from the spinning Diskos; bolder when it stops. 2 hits. Throws stones at range |
| **Silent One** | Tall, shrouded, gliding. Cannot be killed | Notices light, the Word, and running, in that order | Walk away, dark and slow. If it reaches you, you are Destroyed. Its approach removes sound from the world |
| **Giant** | 6 m tall, slow, tends the Kilns | Sight cone, heavy tread shakes the ground | Time your crossing, use cover. Can be staggered by the Roar; not worth fighting |
| **Watcher of the North-East** | A living hill with one huge bell-shaped ear and a ring of blue light above its head | Hears everything | Not a fight: a *place*. Its ear quivers as you make noise. At full quiver, the Land wakes |
| **The House of Silence** | A lit house on a low hill, doors always open, in which nothing has ever made a sound | Knows | Pulls you: the camera drifts, controls lean towards it. Turn away, spin the Diskos, or answer the Word to break its hold |

Fairness rules: every attack has a sound tell *and* a visual tell; nothing hits from off-screen without a warning; hunters lose you if you break sight and stay quiet for about 8 s; checkpoints are never more than 3 minutes apart and a retry takes under 3 seconds.

**Awareness** runs unaware, uneasy, seeking, hunting, returning. The player reads it through behaviour and sound first, and through a subtle edge-of-screen shimmer (which can be made a strong indicator in the accessibility options).

## 4. Fire-holes
Small vents of red fire in the ground. Sit, and the Wanderer eats his tablets, watches the dark, and speaks a memory. This saves the game, restores vigour and charge, and is where a good deal of the story lives. A resting player can listen to the **Records** (codex) read aloud.

## 5. Chapters

Order, scene id, length, and the one thing each does that no other does.

### Prologue. `prologue`: The Days of Light (3 min)
The only sunlight in the game. A summer meadow, a gate, a woman with her back to you, humming the main theme. You learn to look and walk. With every step towards her the sun ages: gold, red, ember, out. The grass goes to ash and the hum thins to wind. You are still walking, in the dark, when one small light appears impossibly high above. Title.
*Teaches: move, look. Feeling: loss before you know what you had.*

### 1. `redoubt`: The Last Redoubt (7 min)
The Tower of Observation, eight miles up. Brass, grey metal, a hundred instruments whispering. The Master Monstruwacan (old, dry, kind) lets you use the **Great Spy-Glass**: pan across the whole Land and he names what you find (the North-West Watcher above the Red Pit, the House of Silence, the Road Where the Silent Ones Walk, the Giants' Kilns, the Headland From Which Strange Things Peer, the Watcher of the North-East). This is a map of what is to come. Then the instruments fall quiet and *you hear her*. Learn to listen, learn the Word, answer it. She is Naani, of the Lesser Redoubt, whose lights are failing. Then her voice stops.
You choose to go (there is only one answer, but we let the player be the one who says it). Armour. The Diskos wakes in your hand. The Great Gate: the whole lower city goes dark so that no light shall betray your leaving, and between two lines of silent men who raise the Diskos reversed, you walk out.
*Teaches: listen, call. Feeling: being loved by a whole people, and leaving them.*

### 2. `circle`: The Grey Dunes (11 min)
Step over the glowing Circle that keeps the evil out. Turn round: the first full view of the Pyramid, embrasures climbing out of sight, a murmur coming down from millions. Then your back to it.
Moss-bushes, grey dunes, fire-holes. First stealth against a lone Humpt Man; first use of the Diskos; first Night-Hounds, heard long before they are seen. Cross the Road between two Silent Ones. Pass beneath the **Watcher of the North-East**, close enough to see the folds of its hide, with its ear quivering above you: a long walk where the only enemy is your own noise.
*Teaches: light, noise, fight, hide. Feeling: smallness.*

### 3. `house`: The House of Silence (10 min)
Naani's voice, near, warm, telling you to come. There are three calls in the night, and only one of them can say the Word. The false ones lead uphill to a lit house with an open door. As you go nearer, *sound itself leaves the game*: first the wind, then your footsteps, then your breath, until only the beat is left. Ahead of you, other figures in the Redoubt's armour, young men who set out before you, are walking quietly up to the door, and in. You cannot save all of them. You may reach one, if you are quick and willing to be seen.
*Uses the Word as a lie detector. Feeling: temptation, then horror at how gentle it was.*

### 4. `gorge`: The Mighty Slope and the Gas Fountain (11 min)
The end of all light. A slope that goes down for days. **No light at all**, and the Diskos would bring everything on the Slope to you. You throw a stone and listen to where it lands (as he does in the book). Each stone's clatter draws the ground in rings of sound for a few seconds. Some throws make no sound: a pit.
Then, far below, a shudder of blue: the **Great Gas Fountain**, a flame hundreds of feet high that leaps and dies, piping like a monstrous organ. The gorge is lit only while it leaps. Humpt Men move only when it sinks. You cross in its rhythm, from rock to rock.
*Feeling: blindness, then a cathedral.*

### 5. `lesser`: The Dark Pyramid (8 min)
The Lesser Redoubt, a mile high and entirely dark. Its people are gone out into the night. The gate stands open. You follow a thread of the true Word, very faint, through wreckage and by dark water, with something large breathing in the building. The Diskos wakes a dying Earth-Current conduit: for ten seconds every window in the pyramid lights, one last time, and shows you where she is, and what is near her.
You find her by a fire-hole, a stone in her hand, ready to fight. She does not believe you. She has heard false voices too. So she makes *you* say the Word. (The player beats it. This is why we taught it.) She answers it aloud. "Mirdath," he says, and she knows a name nobody ever told her.
*Feeling: the reason for everything.*

### 6. `homeward`: The Homeward Way (9 min)
The House country again, from the other side, together. Hold *Hand* to walk hand in hand: quieter, steadier, and she leads you around what she hears. She names creatures before you can see them, points, and pulls you down. She can hold the Diskos's light while you work. At one fire-hole she asks what the sun was like. The two of you are nearly past the House when it notices her. She stops mid-sentence. The light goes out of the scene.
*Feeling: company. Then the cost of it.*

### 7. `last_mile`: The Calling of the Millions (8 min)
You carry her. You cannot run, cannot hide, and can only strike with one hand. The Grey Dunes again, awake: the Great Laughter from the east, the Watchers astir, hounds baying on both sides. But the Redoubt has seen you. A light flashes from the Tower in the Set Speech: *Keep good courage.* Then, one voice, then ten, then a million, they begin to beat the Master-Word for you, and the choir becomes the shield: walk in its rhythm, inside its light, and the dark cannot close. Three ancient weapons wake in the sides of the Pyramid. The hounds come anyway. The Circle dims to nothing to feed the guns. The Gate opens, and an army walks out.
*The set piece of the game. Everything we taught, at once, with your hands full.*

### Epilogue. `last_road`: The Last Road (5 min)
The Country of Silence, a hundred miles beneath the Pyramid, a valley of the dead lit by the luminous breath of the Earth-Current. She lies on the moving road in a white garment sewn with yellow flowers. The Millions sing the Calling Song, one valley to the next. You may walk beside her as far as you can bear. At the edge of the light, she moves. Control returns to the player for one thing: *run.*
Then the Underground Fields: made light, real grass, the gate from the prologue remembered and rebuilt, and she is humming. This time she turns round.
*Feeling: earned joy.*

## 6. Presentation

- **No bars on screen by default.** Vigour is the light in the seams of his armour, charge is the segments of the disc, danger is sound and shimmer. A classic HUD can be turned on.
- **Voice**: every line of story is spoken, with subtitles on by default. Speakers: the Wanderer (narrator and in the moment), Naani, Mirdath (Naani's voice, lighter, closer), the Master Monstruwacan, the False Voice, the Gate-Warden, the Youth, the Millions.
- **Music**: one theme (Mirdath's) that is never heard whole until the end. Chapters carry fragments of it. The Master-Word's rhythm is hidden in the percussion of nearly everything.
- **Records**: 24 short entries, quoted from the novel, unlocked by looking at, surviving or finding things; all read aloud.

## 7. Accessibility and comfort (requirements, not extras)
Remappable controls for keyboard, mouse and pad; hold/toggle for every held action; subtitle size, background and speaker names; captions for important sounds with direction; the Word readable by eye; screen-shake, camera sway, flashes and motion blur each adjustable to zero; brightness calibration on first launch; three difficulties plus separate assists (stealth forgiveness, slower rhythm windows, invulnerability, skip the current encounter); a guidance pulse that shows the way on request; pause anywhere including cutscenes; hold-to-skip on every cutscene but the very last; menus fully usable by keyboard or pad; dark ("Night") and light ("Vellum") menu themes with a manual switch.

## 8. Difficulty

| | Wanderer (story) | Adventurer (default) | Lone (hard) |
|---|---|---|---|
| Damage taken | x0.45 | x1 | x1.5 |
| Detection speed | x0.6 | x1 | x1.35 |
| Attack tells | +35% | normal | -10% |
| Word rhythm window | ±0.35 s | ±0.22 s | ±0.14 s |

## 9. Out of scope
Crafting, inventory management, skill trees, open world, multiplayer, collectathons, online services, telemetry.

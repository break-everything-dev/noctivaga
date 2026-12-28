class_name RenderLayers
extends RefCounted
## Render layers, so that a light a kilometre wide need not draw the shadow of every bush.
## Set a light's [code]shadow_caster_mask[/code] from these; cameras see all of them.

## Ground, rocks, buildings, people: the default layer.
const WORLD := 1
## Bushes, grass, pebbles: they only cast shadows for small lights close by.
const GROWTH := 1 << 1
## The Watchers and other things of their size.
const MONUMENT := 1 << 19
const EVERYTHING := (1 << 20) - 1

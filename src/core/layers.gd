class_name Layers
extends RefCounted
## Collision layers by name (docs/ARCHITECTURE.md, section 2). Never write layer numbers in code.

const WORLD := 1 << 0
const PLAYER := 1 << 1
const CREATURE := 1 << 2
const COMPANION := 1 << 3
const THROWN := 1 << 4
const HURTBOX := 1 << 5
const HITBOX := 1 << 6
const TRIGGER := 1 << 7
const INTERACTABLE := 1 << 8

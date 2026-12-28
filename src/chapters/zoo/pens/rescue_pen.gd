extends ZooPen
## A hound has Naani. One blow frees her.

const _NAANI := "res://src/companion/naani.tscn"
const _HOUND := "res://src/creatures/night_hound/night_hound.tscn"


func build() -> void:
	rocks(8, 30.0)
	var naani := put(_NAANI, Vector3(5, 0, 6)) as Naani
	var hound := put(_HOUND, Vector3(6.5, 0, 4.5)) as NightHound
	await get_tree().create_timer(1.0, false).timeout
	naani.seize(hound)

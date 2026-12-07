class_name Intel
extends RefCounted
## Fog of war update and the memory of enemy structures seen. An army only
## knows what its own units, structures and radar reveal.

const HIGH_GROUND_BONUS := 3.0


static func update(world: SimWorld, army: Army) -> void:
	var fog := army.fog
	fog.begin()
	for u in world.units:
		if u.alive and u.army == army.index:
			var r: float = u.vision
			if not u.is_air() and world.map.level(int(u.pos.x), int(u.pos.y)) >= 1.5:
				r += HIGH_GROUND_BONUS
			fog.stamp(u.pos, r)
	for b in world.buildings:
		if b.alive and b.army == army.index:
			var r: float = b.vision
			if not b.built:
				r = 3.0
			elif b.type == "radar" and b.power_eff <= 0.0:
				r = 6.0
			elif b.has_weapons() and world.map.level(int(b.pos.x), int(b.pos.y)) >= 1.5:
				r += HIGH_GROUND_BONUS
			fog.stamp(b.pos, r)
	fog.finish()
	# Remember enemy structures; forget those seen destroyed.
	for b in world.buildings:
		if b.alive and b.army != army.index and world.visible_to(army.index, b):
			army.known_buildings[b.id] = {"type": b.type, "army": b.army, "pos": b.pos,
				"tile": b.tile, "size": b.size, "built": b.built}
	for id in army.known_buildings.keys():
		var k: Dictionary = army.known_buildings[id]
		if fog.is_visible(k.pos) and world.get_entity(id) == null:
			army.known_buildings.erase(id)

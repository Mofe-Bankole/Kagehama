extends Node3D
## Dresses the greybox bell courtyard as the Fallen Estate (WORLD_AND_LEVEL
## DESIGN section 2): plaster-and-timber walls over the greybox ones (their
## colliders stay), the lord's veranda on the east with a row of blank
## memorial tablets, the rack with sword-shaped gaps, the gate on the south
## wall, fallen roof tiles at the edges (the centre stays clear), ash and
## the sea beyond the wall.

@export var courtyard: Node3D


func _ready() -> void:
	for n in ["WallNorth", "WallSouth", "WallEast", "WallWest", "Pillar1", "Pillar2", "Pillar3"]:
		var mesh := courtyard.get_node_or_null(NodePath(n + "/Mesh")) as MeshInstance3D
		if mesh:
			mesh.visible = false
	var kit := EstateKit.new(77)
	kit.wall_x(-16, 16, -15.5, 4.0)
	kit.wall_x(-16, -2.4, 15.5, 4.0)
	kit.wall_x(2.4, 16, 15.5, 4.0)
	kit.wall_z(-15.5, 15.5, 15.5, 4.0)
	kit.wall_z(-15.5, 15.5, -15.5, 4.0)
	# The gate Akitsune came through, shut behind him now.
	kit.gate(Vector3(0, 0, 15.3), 4.2, 4.1, false)
	kit.box(Vector3(0, 1.9, 15.6), Vector3(4.0, 3.8, 0.1), kit.WOOD_DARK)
	# The greybox pillars become timber posts on stone.
	for p in [Vector3(-7, 0, -4), Vector3(7, 0, -4), Vector3(-8, 0, 6)]:
		kit.box(p + Vector3(0, 0.3, 0), Vector3(1.2, 0.6, 1.2), kit.STONE_DARK)
		kit.box(p + Vector3(0, 2.3, 0), Vector3(0.7, 3.4, 0.7), kit.WOOD_DARK)
		kit.box(p + Vector3(0, 3.9, 0), Vector3(1.0, 0.25, 1.0), kit.WOOD)
	_veranda(kit)
	kit.sword_rack(Vector3(-14.6, 0, 1.0), 1.0, 9, [2, 6])
	for side in [-1.0, 1.0]:
		kit.tiles(Vector3(side * 13.0, 0, 6), Vector2(1.0, 7), 28)
	kit.tiles(Vector3(-6, 0, 13.6), Vector2(5, 0.7), 18)
	kit.rubble(Vector3(-13.6, 0, -13.4), 1.1, 14)
	kit.rubble(Vector3(13.4, 0, 13.2), 0.9, 10)
	kit.commit(self)
	EstateKit.ash(self, Vector3(0, 7, 0), Vector3(14, 3, 14), 260)
	EstateKit.sea(self)


## The lord's viewing platform, east side, facing the bell.
func _veranda(kit: EstateKit) -> void:
	var x0 := 11.0
	var depth := 3.8
	var z0 := -10.5
	var z1 := 2.5
	var cz := (z0 + z1) * 0.5
	var len := z1 - z0
	var cx := x0 + depth * 0.5
	kit.box(Vector3(cx, 0.6, cz), Vector3(depth, 0.16, len), kit.WOOD, Vector3.ZERO, true)
	kit.box(Vector3(cx, 0.26, cz), Vector3(depth - 0.3, 0.52, len - 0.3), kit.WOOD_DARK)
	kit.box(Vector3(x0 - 0.35, 0.18, cz), Vector3(0.5, 0.36, len * 0.5), kit.STONE)
	for i in 5:
		var z := z0 + len * i / 4.0
		kit.box(Vector3(x0 + 0.15, 2.0, z), Vector3(0.24, 2.8, 0.24), kit.WOOD_DARK)
	kit.box(Vector3(cx + 0.2, 3.45, cz), Vector3(depth + 1.0, 0.16, len + 0.6), kit.TILE, Vector3(0, 0, -0.22))
	kit.box(Vector3(x0 + 0.15, 3.3, cz), Vector3(0.26, 0.24, len), kit.WOOD)
	# The memorial tablets: a row of names, every one of them gone.
	kit.tablets(Vector3(x0 + 2.5, 0.68, cz), 11, 1.05, Vector3(0, 0, 1))

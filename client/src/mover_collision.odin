package src

import "core:c"
import b3 "vendor:box3d"

MAX_MOVER_PLANES :: 16
RIGID_PUSH_LIMIT :: 3.402823e38

Mover_Plane_Collector :: struct {
	planes: ^[MAX_MOVER_PLANES]b3.CollisionPlane,
	count:  int,
}

resolve_mover_collisions :: proc(world_id: b3.WorldId, player_pos: ^b3.Pos, capsule: b3.Capsule, filter: b3.QueryFilter) {
	planes: [MAX_MOVER_PLANES]b3.CollisionPlane
	collector := Mover_Plane_Collector {
		planes = &planes,
	}

	b3.World_CollideMover(world_id, player_pos^, capsule, filter, collect_mover_planes, cast(rawptr)&collector)

	if collector.count > 0 {
		result := b3.SolvePlanes(b3.Vec3{}, raw_data(planes[:]), c.int(collector.count))
		player_pos.x += result.delta.x
		player_pos.y += result.delta.y
		player_pos.z += result.delta.z
	}
}

collect_mover_planes :: proc "c" (_: b3.ShapeId, results: [^]b3.PlaneResult, result_count: c.int, ctx: rawptr) -> bool {
	collector := cast(^Mover_Plane_Collector)ctx

	for i in 0 ..< int(result_count) {
		if collector.count >= MAX_MOVER_PLANES {
			return false
		}

		result := results[i]
		collector.planes^[collector.count] = b3.CollisionPlane {
			plane        = result.plane,
			pushLimit    = RIGID_PUSH_LIMIT,
			clipVelocity = true,
		}
		collector.count += 1
	}

	return true
}
package src

import b3 "vendor:box3d"
import rl "vendor:raylib"

create_static_map_collision :: proc(world_id: b3.WorldId, map_model: rl.Model) {
	map_body_def := b3.DefaultBodyDef()
	map_body_def.type = .staticBody
	map_body := b3.CreateBody(world_id, map_body_def)

	shape_def := b3.DefaultShapeDef()

	for i in 0 ..< int(map_model.meshCount) {
		mesh := map_model.meshes[i]

		vertices := make([]b3.Vec3, mesh.vertexCount)
		for v in 0 ..< int(mesh.vertexCount) {
			vertices[v] = {
				mesh.vertices[v * 3 + 0],
				mesh.vertices[v * 3 + 1],
				mesh.vertices[v * 3 + 2],
			}
		}

		indices := make([]i32, mesh.triangleCount * 3)
		for t in 0 ..< int(mesh.triangleCount * 3) {
			indices[t] = i32(mesh.indices[t])
		}

		mesh_def := b3.MeshDef {
			vertices      = raw_data(vertices),
			vertexCount   = i32(mesh.vertexCount),
			indices       = raw_data(indices),
			triangleCount = mesh.triangleCount,
			weldVertices  = true,
			weldTolerance = 0.001,
		}

		mesh_data := b3.CreateMesh(mesh_def, nil, 0)
		_ = b3.CreateMeshShape(map_body, shape_def, mesh_data, {1, 1, 1})
	}
}

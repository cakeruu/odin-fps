package src

import b3 "vendor:box3d"
import rl "vendor:raylib"
import c "core:c"
import fmt "core:fmt"

draw_player_capsule_gizmo :: proc(player_pos: b3.Pos, capsule: b3.Capsule) {
	start := rl.Vector3{player_pos.x + capsule.center1.x, player_pos.y + capsule.center1.y, player_pos.z + capsule.center1.z}
	end := rl.Vector3{player_pos.x + capsule.center2.x, player_pos.y + capsule.center2.y, player_pos.z + capsule.center2.z}

	rl.DrawCapsuleWires(start, end, capsule.radius, 16, 8, rl.RED)
	rl.DrawLine3D(start, end, rl.YELLOW)
	rl.DrawSphereWires(start, capsule.radius, 8, 8, rl.GREEN)
	rl.DrawSphereWires(end, capsule.radius, 8, 8, rl.BLUE)
}

draw_player_capsule_avatar :: proc(player_pos: b3.Pos, capsule: b3.Capsule) {
	start, end := capsule_world_points(player_pos, capsule)
	rl.DrawCapsule(start, end, capsule.radius, 16, 8, rl.BLUE)
	rl.DrawCapsuleWires(start, end, capsule.radius, 16, 8, rl.DARKBLUE)
}

capsule_world_points :: proc(player_pos: b3.Pos, capsule: b3.Capsule) -> (start, end: rl.Vector3) {
	start = {player_pos.x + capsule.center1.x, player_pos.y + capsule.center1.y, player_pos.z + capsule.center1.z}
	end = {player_pos.x + capsule.center2.x, player_pos.y + capsule.center2.y, player_pos.z + capsule.center2.z}
	return
}

draw_map_collisions :: proc(map_model: rl.Model) {
	for i in 0 ..< int(map_model.meshCount) {
		mesh := map_model.meshes[i]

		for t in 0 ..< int(mesh.triangleCount) {
			i0 := int(mesh.indices[t * 3 + 0])
			i1 := int(mesh.indices[t * 3 + 1])
			i2 := int(mesh.indices[t * 3 + 2])

			a := rl.Vector3{mesh.vertices[i0 * 3 + 0], mesh.vertices[i0 * 3 + 1], mesh.vertices[i0 * 3 + 2]}
			b := rl.Vector3{mesh.vertices[i1 * 3 + 0], mesh.vertices[i1 * 3 + 1], mesh.vertices[i1 * 3 + 2]}
			c := rl.Vector3{mesh.vertices[i2 * 3 + 0], mesh.vertices[i2 * 3 + 1], mesh.vertices[i2 * 3 + 2]}

			rl.DrawLine3D(a, b, rl.GREEN)
			rl.DrawLine3D(b, c, rl.GREEN)
			rl.DrawLine3D(c, a, rl.GREEN)
		}
	}
}

CAPSULE_UI_STEP :: f32(0.05)
CAPSULE_UI_RADIUS_STEP :: f32(0.025)

draw_capsule_debug_ui :: proc(capsule: ^b3.Capsule) {
	panel := rl.Rectangle{20, 20, 360, 180}
	rl.DrawRectangleRec(panel, rl.Fade(rl.RAYWHITE, 0.88))
	rl.DrawRectangleLinesEx(panel, 2, rl.DARKGRAY)

	rl.DrawText("Free Cam Capsule Tuning", 36, 34, 20, rl.BLACK)
	rl.DrawText("Hold RMB to look. Click buttons to edit.", 36, 58, 14, rl.DARKGRAY)

	draw_capsule_value_row("center1.y", &capsule^.center1.y, 36, 88, CAPSULE_UI_STEP, -10, 10)
	draw_capsule_value_row("center2.y", &capsule^.center2.y, 36, 120, CAPSULE_UI_STEP, -10, 10)
	draw_capsule_value_row("radius", &capsule^.radius, 36, 152, CAPSULE_UI_RADIUS_STEP, 0.05, 10)
}

draw_capsule_value_row :: proc(label: cstring, value: ^f32, x, y: c.int, step, min_value, max_value: f32) {
	rl.DrawText(label, x, y + 6, 18, rl.BLACK)
	rl.DrawText(fmt.ctprintf("%.2f", value^), x + 112, y + 6, 18, rl.DARKBLUE)

	if debug_button(rl.Rectangle{f32(x + 190), f32(y), 34, 28}, "-") {
		value^ = clamp(value^ - step, min_value, max_value)
	}
	if debug_button(rl.Rectangle{f32(x + 232), f32(y), 34, 28}, "+") {
		value^ = clamp(value^ + step, min_value, max_value)
	}
}

debug_button :: proc(rect: rl.Rectangle, label: cstring) -> bool {
	mouse := rl.GetMousePosition()
	hovered := rl.CheckCollisionPointRec(mouse, rect)

	color := rl.LIGHTGRAY
	if hovered {
		color = rl.GRAY
	}

	rl.DrawRectangleRec(rect, color)
	rl.DrawRectangleLinesEx(rect, 1, rl.DARKGRAY)

	text_width := rl.MeasureText(label, 20)
	text_x := c.int(rect.x + rect.width / 2 - f32(text_width) / 2)
	text_y := c.int(rect.y + 4)
	rl.DrawText(label, text_x, text_y, 20, rl.BLACK)

	return hovered && rl.IsMouseButtonPressed(.LEFT)
}
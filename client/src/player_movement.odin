package src

import "core:math"
import "core:math/linalg"
import b3 "vendor:box3d"
import rl "vendor:raylib"

PLAYER_WALK_SPEED :: f32(8.0)
FREE_CAMERA_SPEED :: f32(10.0)
FREE_CAMERA_FAST_SPEED :: f32(25.0)
JUMP_SPEED :: f32(10.0)
GRAVITY :: f32(30)
GROUND_PROBE_DISTANCE :: f32(0.1)
PLAYER_CAMERA_HEIGHT_PERCENT :: f32(0.8)

get_camera_axes :: proc(yaw, pitch: f32) -> (forward, right: rl.Vector3) {
	forward = {math.cos(pitch) * math.sin(yaw), math.sin(pitch), math.cos(pitch) * math.cos(yaw)}
	right = {math.cos(yaw), 0, -math.sin(yaw)}
	return
}

get_player_camera_offset_y :: proc(capsule: b3.Capsule) -> f32 {
	bottom := capsule.center1.y - capsule.radius
	top := capsule.center2.y + capsule.radius
	return bottom + (top - bottom) * PLAYER_CAMERA_HEIGHT_PERCENT
}

update_free_camera :: proc(camera: ^rl.Camera3D, forward, right: rl.Vector3, dt: f32) {
	move: rl.Vector3
	if rl.IsKeyDown(.W) {move += forward}
	if rl.IsKeyDown(.S) {move -= forward}
	if rl.IsKeyDown(.D) {move -= right}
	if rl.IsKeyDown(.A) {move += right}
	if rl.IsKeyDown(.SPACE) {move.y += 1}
	if rl.IsKeyDown(.LEFT_CONTROL) {move.y -= 1}

	speed := FREE_CAMERA_SPEED
	if rl.IsKeyDown(.LEFT_SHIFT) {
		speed = FREE_CAMERA_FAST_SPEED
	}

	if linalg.length(move) > 0 {
		camera.position += linalg.normalize(move) * speed * dt
	}
}

update_collision_player :: proc(world_id: b3.WorldId, player_pos: ^b3.Pos, velocity_y: ^f32, capsule: b3.Capsule, filter: b3.QueryFilter, forward, right: rl.Vector3, dt: f32) {
	move := get_move_input(forward, right, dt)

	horizontal := b3.Vec3{move.x, 0, move.z}
	h_fraction := b3.World_CastMover(world_id, player_pos^, capsule, horizontal, filter, nil, nil)
	player_pos.x += horizontal.x * h_fraction
	player_pos.z += horizontal.z * h_fraction
	resolve_mover_collisions(world_id, player_pos, capsule, filter)

	if is_player_grounded(world_id, player_pos^, capsule, filter) {
		if rl.IsKeyPressed(.SPACE) {
			velocity_y^ = JUMP_SPEED
		} else {
			velocity_y^ = 0
		}
	} else {
		velocity_y^ -= GRAVITY * dt
	}

	vertical := b3.Vec3{0, velocity_y^ * dt, 0}
	v_fraction := b3.World_CastMover(world_id, player_pos^, capsule, vertical, filter, nil, nil)
	player_pos.y += vertical.y * v_fraction
	resolve_mover_collisions(world_id, player_pos, capsule, filter)
}

get_move_input :: proc(forward, right: rl.Vector3, dt: f32) -> rl.Vector3 {
	move: rl.Vector3
	if rl.IsKeyDown(.W) {move += forward}
	if rl.IsKeyDown(.S) {move -= forward}
	if rl.IsKeyDown(.D) {move -= right}
	if rl.IsKeyDown(.A) {move += right}
	move.y = 0

	if linalg.length(move) > 0 {
		move = linalg.normalize(move) * PLAYER_WALK_SPEED * dt
	}

	return move
}

is_player_grounded :: proc(world_id: b3.WorldId, player_pos: b3.Pos, capsule: b3.Capsule, filter: b3.QueryFilter) -> bool {
	ground_probe := b3.Vec3{0, -GROUND_PROBE_DISTANCE, 0}
	ground_fraction := b3.World_CastMover(world_id, player_pos, capsule, ground_probe, filter, nil, nil)
	return ground_fraction < 1.0
}

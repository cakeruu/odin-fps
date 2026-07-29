package client

import "core:fmt"
import "core:net"
import "src"
import b3 "vendor:box3d"
import rl "vendor:raylib"
import rg "vendor:raylib/rlgl"
import c "core:c"

main :: proc() {
	fmt.println("Remote_Player struct size: ", size_of(Remote_Player))
	connection, connected := ws_connect("localhost:8080")
	if !connected {
		fmt.println("Failed to connect to server")
		return
	}
	defer net.close(connection)
	network: Network_State
	network_thread := start_network_thread(&network, connection)
	defer stop_network_thread(&network, network_thread)

	rl.SetConfigFlags({.WINDOW_RESIZABLE})
	rl.InitWindow(1280, 720, "FPS + Box3D")
	rl.SetWindowMinSize(800, 450)
	rl.SetWindowFocused()
	rl.SetTargetFPS(120)
	rl.DisableCursor()


	world_def := b3.DefaultWorldDef()
	world_def.gravity = {0, -9.8, 0}
	world_id := b3.CreateWorld(world_def)
	defer b3.DestroyWorld(world_id)

	map_model := rl.LoadModel("assets/hospital/source/TownHospital01Normal.glb")

	defer rl.UnloadModel(map_model)
	defer rl.CloseWindow()

	src.create_static_map_collision(world_id, map_model)

	player_capsule := b3.Capsule {
		center1 = {0, 0.5, 0},
		center2 = {0, 4, 0},
		radius  = 0.4,
	}
	player_pos: b3.Pos = {6, 2, 6}
	last_sent_pos := player_pos
	has_sent_pos := false
	remote_players: [MAX_REMOTE_PLAYERS]Remote_Player
	velocity_y: f32
	yaw, pitch: f32
	camera := rl.Camera3D {
		up         = {0, 1, 0},
		fovy       = 60,
		projection = .PERSPECTIVE,
	}
	filter := b3.DefaultQueryFilter()

	free := false

	for !rl.WindowShouldClose() {
		dt := rl.GetFrameTime()
		copy_remote_players(&network, &remote_players)

		if rl.IsKeyPressed(.F) {
			free = !free
			if free {
				rl.EnableCursor()
			} else {
				rl.DisableCursor()
			}
		}

		b3.World_Step(world_id, 0.02, 4)

		mouse_delta := rl.GetMouseDelta()
		if !free || rl.IsMouseButtonDown(.MIDDLE) {
			yaw -= mouse_delta.x * 0.003
			pitch = clamp(pitch - mouse_delta.y * 0.003, -1.5, 1.5)
		}

		forward, right := src.get_camera_axes(yaw, pitch)

		if free {
			src.update_free_camera(&camera, forward, right, dt)
		} else {
			src.update_collision_player(world_id, &player_pos, &velocity_y, player_capsule, filter, forward, right, dt)
			camera_y := player_pos.y + src.get_player_camera_offset_y(player_capsule)
			camera.position = {player_pos.x, camera_y, player_pos.z}
			if !has_sent_pos || player_position_changed(player_pos, last_sent_pos) {
				publish_local_player_state(&network, player_pos, player_capsule)
				last_sent_pos = player_pos
				has_sent_pos = true
			}
		}
		camera.target = camera.position + forward

		rl.BeginDrawing()
		rl.ClearBackground(rl.RAYWHITE)
		rl.BeginMode3D(camera)
		rg.DisableBackfaceCulling()
		rl.DrawModel(map_model, {0, 0, 0}, 1.0, rl.WHITE)
		rg.EnableBackfaceCulling()
		for remote in remote_players {
			if remote.active {
				src.draw_player_capsule_avatar(remote.pos, remote.capsule)
			}
		}
		if free {
			src.draw_player_capsule_gizmo(player_pos, player_capsule)
			src.draw_map_collisions(map_model)
		}
		rl.EndMode3D()
		if free {
			src.draw_capsule_debug_ui(&player_capsule)
		}

		fps_text := fmt.ctprintf("%d FPS", rl.GetFPS())
		font_size := c.int(20)
		text_width := rl.MeasureText(fps_text, font_size)

		rl.DrawText(fps_text, rl.GetScreenWidth() - text_width - 10, 10, font_size, rl.LIME)

		rl.EndDrawing()
	}
}

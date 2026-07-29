package client

import "core:fmt"
import "core:net"
import "core:strconv"
import "core:strings"
import "core:sync"
import "core:thread"
import "core:time"
import b3 "vendor:box3d"

MAX_REMOTE_PLAYERS :: 32

Remote_Player :: struct {
	active:  bool,
	id:      u64,
	pos:     b3.Pos,
	capsule: b3.Capsule,
}

Network_State :: struct {
	mutex:          sync.Mutex,
	connection:     net.TCP_Socket,
	running:        bool,
	local_pos:      b3.Pos,
	local_capsule:  b3.Capsule,
	local_dirty:    bool,
	remote_players: ^[MAX_REMOTE_PLAYERS]Remote_Player,
}

start_network_thread :: proc(state: ^Network_State, connection: net.TCP_Socket) -> ^thread.Thread {
	state.connection = connection
	state.running = true
	state.remote_players = new([MAX_REMOTE_PLAYERS]Remote_Player)

	t := thread.create(network_thread_proc)
	if t != nil {
		t.data = state
		thread.start(t)
	}
	return t
}

stop_network_thread :: proc(state: ^Network_State, t: ^thread.Thread) {
	sync.lock(&state.mutex)
	state.running = false
	sync.unlock(&state.mutex)

	if t != nil {
		thread.destroy(t)
	}
	if state.remote_players != nil {
		free(state.remote_players)
		state.remote_players = nil
	}
}

publish_local_player_state :: proc(state: ^Network_State, pos: b3.Pos, capsule: b3.Capsule) {
	sync.lock(&state.mutex)
	state.local_pos = pos
	state.local_capsule = capsule
	state.local_dirty = true
	sync.unlock(&state.mutex)
}

copy_remote_players :: proc(state: ^Network_State, out: ^[MAX_REMOTE_PLAYERS]Remote_Player) {
	sync.lock(&state.mutex)
	if state.remote_players != nil {
		out^ = state.remote_players^
	}
	sync.unlock(&state.mutex)
}

network_thread_proc :: proc(t: ^thread.Thread) {
	state := cast(^Network_State)t.data

	for {
		sync.lock(&state.mutex)
		running := state.running
		dirty := state.local_dirty
		pos := state.local_pos
		capsule := state.local_capsule
		if dirty {
			state.local_dirty = false
		}
		sync.unlock(&state.mutex)

		if !running {
			break
		}

		if dirty {
			send_local_player_state(state.connection, pos, capsule)
		}

		ws_poll_text_messages(state.connection, handle_network_message, state)
		time.sleep(5 * time.Millisecond)
	}
}

handle_network_message :: proc(msg: string, ctx: rawptr) {
	state := cast(^Network_State)ctx

	sync.lock(&state.mutex)
	handle_multiplayer_message(msg, state.remote_players)
	sync.unlock(&state.mutex)
}

send_local_player_state :: proc(connection: net.TCP_Socket, pos: b3.Pos, capsule: b3.Capsule) {
	msg := fmt.tprintf(
		"pos %.4f %.4f %.4f %.4f %.4f %.4f",
		pos.x,
		pos.y,
		pos.z,
		capsule.center1.y,
		capsule.center2.y,
		capsule.radius,
	)
	_ = ws_send_text(connection, msg)
}

handle_multiplayer_message :: proc(msg: string, ctx: rawptr) {
	remote_players := cast(^[MAX_REMOTE_PLAYERS]Remote_Player)ctx
	fields := strings.fields(msg)
	if len(fields) == 0 {
		return
	}

	switch fields[0] {
	case "player":
		parse_player_message(fields, remote_players)
	case "leave":
		parse_leave_message(fields, remote_players)
	}
}

parse_player_message :: proc(fields: []string, remote_players: ^[MAX_REMOTE_PLAYERS]Remote_Player) {
	if len(fields) != 8 {
		return
	}

	id, ok_id := strconv.parse_u64(fields[1])
	x, ok_x := strconv.parse_f32(fields[2])
	y, ok_y := strconv.parse_f32(fields[3])
	z, ok_z := strconv.parse_f32(fields[4])
	center1_y, ok_center1 := strconv.parse_f32(fields[5])
	center2_y, ok_center2 := strconv.parse_f32(fields[6])
	radius, ok_radius := strconv.parse_f32(fields[7])
	if !(ok_id && ok_x && ok_y && ok_z && ok_center1 && ok_center2 && ok_radius) {
		return
	}

	idx := ensure_remote_player(remote_players, id)
	remote_players^[idx] = Remote_Player {
		active = true,
		id     = id,
		pos    = {x, y, z},
		capsule = {
			center1 = {0, center1_y, 0},
			center2 = {0, center2_y, 0},
			radius  = radius,
		},
	}
}

parse_leave_message :: proc(fields: []string, remote_players: ^[MAX_REMOTE_PLAYERS]Remote_Player) {
	if len(fields) != 2 {
		return
	}

	id, ok := strconv.parse_u64(fields[1])
	if !ok {
		return
	}

	if idx, found := find_remote_player(remote_players, id); found {
		remote_players^[idx] = {}
	}
}

ensure_remote_player :: proc(remote_players: ^[MAX_REMOTE_PLAYERS]Remote_Player, id: u64) -> int {
	if idx, ok := find_remote_player(remote_players, id); ok {
		return idx
	}

	for i in 0 ..< MAX_REMOTE_PLAYERS {
		if !remote_players^[i].active {
			return i
		}
	}

	return 0
}

find_remote_player :: proc(remote_players: ^[MAX_REMOTE_PLAYERS]Remote_Player, id: u64) -> (idx: int, ok: bool) {
	for i in 0 ..< MAX_REMOTE_PLAYERS {
		if remote_players^[i].active && remote_players^[i].id == id {
			return i, true
		}
	}
	return -1, false
}

player_position_changed :: proc(a, b: b3.Pos) -> bool {
	return a.x != b.x || a.y != b.y || a.z != b.z
}

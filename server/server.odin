package server

import "core:fmt"
import "core:strconv"
import "core:strings"
import ws "../libs"

SERVER_PORT :: u16(8080)
MAX_PLAYERS :: 32

Player_State :: struct {
	active:    bool,
	client:    ws.Client_Connection,
	x, y, z:   f32,
	center1_y: f32,
	center2_y: f32,
	radius:    f32,
}

players: [MAX_PLAYERS]Player_State

main :: proc() {
	server := ws.Server {
		host = "0.0.0.0",
		port = SERVER_PORT,
		thread_loop = false,
		timeout_ms = 5000,
		evs = ws.Events {
			onopen    = handle_open,
			onclose   = handle_close,
			onmessage = handle_message,
		},
	}
	ws.listen(&server)
}

handle_open :: proc(client: ws.Client_Connection) {
	_ = ensure_player(client)
	fmt.println("Client connected: ", client)

	for player in players {
		if player.active && player.client != client {
			ws.send_text_frame(client, player_message(player))
		}
	}
}

handle_close :: proc(client: ws.Client_Connection) {
	if idx, ok := find_player(client); ok {
		players[idx] = {}
	}

	msg := fmt.tprintf("leave %d", client)
	broadcast_message(msg, client)
	fmt.println("Client disconnected: ", client)
}

handle_message :: proc(client: ws.Client_Connection, msg: []u8, type: ws.Frame_Type) {
	if type != .Text {
		return
	}

	state, ok := parse_position_message(client, string(msg))
	if !ok {
		return
	}

	idx := ensure_player(client)
	players[idx] = state
	broadcast_message(player_message(state), client)
}

ensure_player :: proc(client: ws.Client_Connection) -> int {
	if idx, ok := find_player(client); ok {
		return idx
	}

	for i in 0 ..< MAX_PLAYERS {
		if !players[i].active {
			players[i] = Player_State{active = true, client = client}
			return i
		}
	}

	return 0
}

find_player :: proc(client: ws.Client_Connection) -> (idx: int, ok: bool) {
	for i in 0 ..< MAX_PLAYERS {
		if players[i].active && players[i].client == client {
			return i, true
		}
	}
	return -1, false
}

parse_position_message :: proc(client: ws.Client_Connection, msg: string) -> (state: Player_State, ok: bool) {
	fields := strings.fields(msg)
	if len(fields) != 7 || fields[0] != "pos" {
		return
	}

	x, ok_x := strconv.parse_f32(fields[1])
	y, ok_y := strconv.parse_f32(fields[2])
	z, ok_z := strconv.parse_f32(fields[3])
	center1_y, ok_center1 := strconv.parse_f32(fields[4])
	center2_y, ok_center2 := strconv.parse_f32(fields[5])
	radius, ok_radius := strconv.parse_f32(fields[6])
	if !(ok_x && ok_y && ok_z && ok_center1 && ok_center2 && ok_radius) {
		return
	}

	state = {
		active    = true,
		client    = client,
		x         = x,
		y         = y,
		z         = z,
		center1_y = center1_y,
		center2_y = center2_y,
		radius    = radius,
	}
	return state, true
}

player_message :: proc(player: Player_State) -> string {
	return fmt.tprintf(
		"player %d %.4f %.4f %.4f %.4f %.4f %.4f",
		player.client,
		player.x,
		player.y,
		player.z,
		player.center1_y,
		player.center2_y,
		player.radius,
	)
}

broadcast_message :: proc(msg: string, except: ws.Client_Connection = 0) {
	for player in players {
		if player.active && player.client != except {
			ws.send_text_frame(player.client, msg)
		}
	}
}

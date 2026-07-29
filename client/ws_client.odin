package client

import "core:net"
import "core:strings"

WebSocket_Message_Handler :: proc(msg: string, ctx: rawptr)

ws_connect :: proc(address: string) -> (connection: net.TCP_Socket, ok: bool) {
	connection_err: net.Network_Error
	connection, connection_err = net.dial_tcp(address)
	if connection_err != nil {
		return {}, false
	}

	handshake :=
		"GET / HTTP/1.1\r\n" +
		"Host: localhost:8080\r\n" +
		"Upgrade: websocket\r\n" +
		"Connection: Upgrade\r\n" +
		"Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==\r\n" +
		"Sec-WebSocket-Version: 13\r\n" +
		"\r\n"

	if !ws_send_raw(connection, transmute([]byte)handshake) {
		net.close(connection)
		return {}, false
	}

	response: [1024]byte
	n, recv_err := net.recv(connection, response[:])
	if recv_err != nil || n <= 0 || !strings.contains(string(response[:n]), "101 Switching Protocols") {
		net.close(connection)
		return {}, false
	}

	_ = net.set_blocking(connection, false)
	return connection, true
}

ws_send_text :: proc(connection: net.TCP_Socket, msg: string) -> bool {
	payload := transmute([]byte)msg
	if len(payload) > 125 {
		return false
	}

	frame: [512]byte
	mask := [?]byte{0x12, 0x34, 0x56, 0x78}
	frame[0] = 0x81
	frame[1] = 0x80 | byte(len(payload))
	copy(frame[2:6], mask[:])

	for i in 0 ..< len(payload) {
		frame[6 + i] = payload[i] ~ mask[i % len(mask)]
	}

	return ws_send_raw(connection, frame[:6 + len(payload)])
}

ws_poll_text_messages :: proc(connection: net.TCP_Socket, handler: WebSocket_Message_Handler, ctx: rawptr) {
	buffer: [2048]byte
	n, recv_err := net.recv(connection, buffer[:])
	if recv_err != nil || n <= 0 {
		return
	}

	offset := 0
	for offset + 2 <= n {
		first := buffer[offset]
		second := buffer[offset + 1]
		opcode := first & 0x0F
		masked := (second & 0x80) != 0
		payload_len := int(second & 0x7F)
		header_len := 2

		if payload_len == 126 {
			if offset + 4 > n {
				return
			}
			payload_len = int(buffer[offset + 2]) << 8 | int(buffer[offset + 3])
			header_len = 4
		} else if payload_len == 127 {
			return
		}

		mask_offset := offset + header_len
		payload_offset := mask_offset
		if masked {
			payload_offset += 4
		}

		if payload_offset + payload_len > n {
			return
		}

		if opcode == 1 {
			if masked {
				mask := buffer[mask_offset:payload_offset]
				for i in 0 ..< payload_len {
					buffer[payload_offset + i] = buffer[payload_offset + i] ~ mask[i % 4]
				}
			}
			handler(string(buffer[payload_offset:payload_offset + payload_len]), ctx)
		}

		offset = payload_offset + payload_len
	}
}

ws_send_raw :: proc(connection: net.TCP_Socket, data: []byte) -> bool {
	sent, send_err := net.send(connection, data)
	return send_err == nil && sent == len(data)
}

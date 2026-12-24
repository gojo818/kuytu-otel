class_name MqttLink extends RefCounted
## WebSocket üzerinden küçük bir MQTT 3.1.1 istemcisi (yalnızca QoS 0).
## Oyun sunucusu gerektirmeden internet üzerinden mesaj aktarımı sağlar.
signal message(bytes: PackedByteArray)
var ws := WebSocketPeer.new()
var topic := ""
var ready := false
var failed := false
var _sent_connect := false
var _buf := PackedByteArray()
var _t0 := 0
var _ping := 0

func open(url: String, t: String) -> void:
	topic = t
	_t0 = Time.get_ticks_msec()
	ws.supported_protocols = PackedStringArray(["mqtt"])
	ws.inbound_buffer_size = 262144
	ws.outbound_buffer_size = 262144
	if ws.connect_to_url(url) != OK: failed = true

func close() -> void:
	if ready: _packet(0xE0, PackedByteArray())
	ws.close()

func publish(b: PackedByteArray) -> void:
	if ready: _packet(0x30, _str(topic) + b)

func _str(s: String) -> PackedByteArray:
	var u := s.to_utf8_buffer()
	return PackedByteArray([u.size() >> 8, u.size() & 255]) + u

func _packet(head: int, body: PackedByteArray) -> void:
	var p := PackedByteArray([head])
	var n := body.size()
	while true:
		var b := n % 128
		n >>= 7
		p.append(b | (128 if n > 0 else 0))
		if n == 0: break
	ws.send(p + body, WebSocketPeer.WRITE_MODE_BINARY)

func poll() -> void:
	if failed: return
	ws.poll()
	var now := Time.get_ticks_msec()
	match ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _sent_connect:
				_sent_connect = true
				var cid := "k" + Crypto.new().generate_random_bytes(8).hex_encode()
				_packet(0x10, _str("MQTT") + PackedByteArray([4, 2, 0, 30]) + _str(cid))
			while ws.get_available_packet_count() > 0: _buf.append_array(ws.get_packet())
			_parse()
			if ready and now - _ping > 12000:
				_ping = now
				_packet(0xC0, PackedByteArray())
		WebSocketPeer.STATE_CLOSED:
			failed = true
	if not ready and now - _t0 > 9000: failed = true

func _parse() -> void:
	while _buf.size() >= 2:
		var n := 0
		var i := 1
		var sh := 0
		while true:
			if i >= _buf.size(): return
			var b := _buf[i]
			n |= (b & 127) << sh
			i += 1
			sh += 7
			if b & 128 == 0: break
			if sh > 21:
				failed = true
				return
		if _buf.size() < i + n: return
		var body := _buf.slice(i, i + n)
		var kind := _buf[0] >> 4
		_buf = _buf.slice(i + n)
		match kind:
			2:
				if body.size() < 2 or body[1] != 0: failed = true
				else: _packet(0x82, PackedByteArray([0, 1]) + _str(topic) + PackedByteArray([0]))
			9:
				if body.size() < 3 or body[2] > 2: failed = true
				else: ready = true
			3:
				if body.size() > 2:
					var tl := (body[0] << 8) | body[1]
					message.emit(body.slice(2 + tl))
